const crypto = require('node:crypto');
const {
  BookingStatus,
  OfferStatus,
  MessageType,
  Role,
  FlagType,
  FlagSeverity,
  FlagStatus,
} = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

const ACTIVE_JOB_STATUSES = [
  BookingStatus.accepted,
  BookingStatus.on_the_way,
  BookingStatus.in_progress,
];

const BOOKING_INCLUDE = {
  customer: {
    select: {
      id: true,
      name: true,
      email: true,
      phone: true,
      languagePref: true,
    },
  },
  worker: {
    include: {
      user: {
        select: {
          id: true,
          name: true,
          phone: true,
          languagePref: true,
        },
      },
    },
  },
  review: {
    select: {
      id: true,
      rating: true,
      qualityRating: true,
      punctualityRating: true,
      priceRating: true,
      behaviourRating: true,
      tags: true,
      comment: true,
      voiceUrl: true,
      voiceTranscript: true,
      createdAt: true,
    },
  },
  priceOffers: {
    orderBy: { createdAt: 'desc' },
    take: 10,
  },
};

const DECLINE_REASON_LABELS = {
  too_far: 'Too far away',
  busy: 'Busy right now',
  wrong_trade: 'Not my trade',
  price_low: 'Budget too low',
  other: 'Declined by worker',
};

function generateStartCode() {
  return String(crypto.randomInt(1000, 10000));
}

function sanitizeBookingForRole(booking, role) {
  if (!booking) return booking;
  if (role === Role.worker) {
    // Workers must obtain the 4-digit startCode verbally/in-person from the customer.
    return { ...booking, startCode: null };
  }
  return booking;
}

async function expireStalePendingBookings() {
  try {
    const res = await prisma.booking.updateMany({
      where: {
        status: BookingStatus.pending,
        requestExpiresAt: { lt: new Date() },
      },
      data: {
        status: BookingStatus.expired,
      },
    });
    return res.count;
  } catch (_) {
    return 0;
  }
}

async function findAlternativeWorkers(category, excludeWorkerId) {
  const workers = await prisma.workerProfile.findMany({
    where: {
      category,
      isVerified: true,
      isSuspended: false,
      isAvailable: true,
      id: { not: excludeWorkerId },
    },
    take: 5,
    include: {
      user: { select: { id: true, name: true, phone: true } },
      reviews: { where: { isHidden: false }, select: { rating: true } },
    },
  });

  return workers.map((w) => {
    const count = w.reviews.length;
    const avg =
      count > 0
        ? Number((w.reviews.reduce((s, r) => s + r.rating, 0) / count).toFixed(1))
        : 0;
    return {
      id: w.id,
      userId: w.userId,
      name: w.user.name,
      category: w.category,
      area: w.area,
      rate: w.rate,
      startingPrice: w.rate,
      isVerified: w.isVerified,
      isAvailable: w.isAvailable,
      avgRating: avg,
      reviewCount: count,
      jobsCompleted: w.jobsCompleted,
    };
  });
}

async function createBooking(customerId, payload) {
  const {
    workerId,
    description,
    address,
    urgency = 'scheduled',
    scheduledDate,
    priceMin,
    priceMax,
    photoUrls = [],
    voiceNoteUrl,
    voiceTranscript,
    aiDiagnosis,
  } = payload;

  const worker = await prisma.workerProfile.findUnique({
    where: { id: workerId },
    select: {
      id: true,
      userId: true,
      category: true,
      rate: true,
      isVerified: true,
      isAvailable: true,
      isSuspended: true,
    },
  });

  if (!worker) {
    throw new AppError('Selected worker was not found.', 404);
  }
  if (worker.isSuspended) {
    throw new AppError('This worker account is currently suspended.', 400);
  }
  if (!worker.isVerified) {
    throw new AppError(
      'Only verified workers can accept bookings. Please choose a Verified Kaarigar.',
      400
    );
  }
  if (worker.userId === customerId) {
    throw new AppError('You cannot book your own worker profile.', 400);
  }

  // Enforce availability + single active job check -> 409 WORKER_BUSY with alternatives (CM6).
  const activeJob = await prisma.booking.findFirst({
    where: {
      workerId: worker.id,
      status: { in: ACTIVE_JOB_STATUSES },
    },
    select: { id: true },
  });

  if (!worker.isAvailable || activeJob) {
    const alternatives = await findAlternativeWorkers(worker.category, worker.id);
    throw new AppError(
      'This Kaarigar is currently busy on another job or unavailable. Please pick another verified worker.',
      409,
      undefined,
      { code: 'WORKER_BUSY', data: { alternatives } }
    );
  }

  const now = Date.now();
  const effectiveScheduled =
    scheduledDate ||
    new Date(now + (urgency === 'now' ? 15 * 60 * 1000 : 2 * 60 * 60 * 1000));
  const requestExpiresAt = new Date(
    now + (urgency === 'now' ? 45 * 1000 : 10 * 60 * 1000)
  );

  const booking = await prisma.booking.create({
    data: {
      customerId,
      workerId: worker.id,
      category: worker.category,
      description,
      address,
      urgency,
      scheduledDate: effectiveScheduled,
      status: BookingStatus.pending,
      priceMin: priceMin ?? worker.rate,
      priceMax: priceMax ?? Math.round(worker.rate * 1.4),
      photoUrls,
      voiceNoteUrl: voiceNoteUrl || null,
      voiceTranscript: voiceTranscript || null,
      aiDiagnosis: aiDiagnosis ?? undefined,
      requestExpiresAt,
    },
    include: BOOKING_INCLUDE,
  });

  return booking;
}

async function listCustomerBookings(customerId, { tab, status } = {}) {
  await expireStalePendingBookings();
  const where = { customerId };

  if (tab === 'active') {
    where.status = {
      in: [
        BookingStatus.pending,
        BookingStatus.accepted,
        BookingStatus.on_the_way,
        BookingStatus.in_progress,
      ],
    };
  } else if (tab === 'past') {
    where.status = BookingStatus.completed;
  } else if (tab === 'cancelled') {
    where.status = {
      in: [BookingStatus.declined, BookingStatus.cancelled, BookingStatus.expired],
    };
  } else if (status && status !== 'all') {
    where.status = status;
  }

  return prisma.booking.findMany({
    where,
    include: BOOKING_INCLUDE,
    orderBy: { createdAt: 'desc' },
  });
}

async function listIncomingWorkerBookings(
  workerUserId,
  { status, onlyPending } = {}
) {
  await expireStalePendingBookings();
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: { id: true },
  });

  if (!profile) return [];

  const where = { workerId: profile.id };
  if (onlyPending) {
    where.status = BookingStatus.pending;
    where.OR = [
      { requestExpiresAt: null },
      { requestExpiresAt: { gt: new Date() } },
    ];
  } else if (status && status !== 'all') {
    where.status = status;
  }

  const list = await prisma.booking.findMany({
    where,
    include: BOOKING_INCLUDE,
    orderBy: { createdAt: 'desc' },
  });

  return list.map((b) => sanitizeBookingForRole(b, Role.worker));
}

async function getBookingById(user, bookingId) {
  await expireStalePendingBookings();
  const booking = await prisma.booking.findUnique({
    where: { id: bookingId },
    include: BOOKING_INCLUDE,
  });

  if (!booking) {
    throw new AppError('Booking not found.', 404);
  }

  const isCustomer = booking.customerId === user.id;
  const isWorker = booking.worker?.userId === user.id;
  const isAdmin = user.role === Role.admin;
  if (!isCustomer && !isWorker && !isAdmin) {
    throw new AppError('You do not have access to this booking.', 403);
  }

  return sanitizeBookingForRole(booking, user.role);
}

async function acceptBooking(workerUserId, bookingId) {
  return prisma.$transaction(async (tx) => {
    const profile = await tx.workerProfile.findUnique({
      where: { userId: workerUserId },
      select: { id: true, isVerified: true, isSuspended: true },
    });

    if (!profile) {
      throw new AppError('Worker profile not found.', 404);
    }
    if (profile.isSuspended) {
      throw new AppError('Suspended accounts cannot accept bookings.', 403);
    }

    // Row-level lock on the worker profile prevents concurrent double-booking accepts.
    await tx.$queryRaw`SELECT id FROM worker_profiles WHERE id = ${profile.id} FOR UPDATE`;

    const existing = await tx.booking.findUnique({
      where: { id: bookingId },
      select: {
        id: true,
        workerId: true,
        status: true,
        requestExpiresAt: true,
        agreedPrice: true,
        priceMin: true,
      },
    });

    if (!existing) {
      throw new AppError('Booking not found.', 404);
    }
    if (existing.workerId !== profile.id) {
      throw new AppError('You can only accept bookings assigned to you.', 403);
    }
    if (existing.status !== BookingStatus.pending) {
      throw new AppError(
        `Booking cannot be accepted from "${existing.status}" state.`,
        400
      );
    }
    if (
      existing.requestExpiresAt &&
      existing.requestExpiresAt.getTime() < Date.now()
    ) {
      await tx.booking.update({
        where: { id: bookingId },
        data: { status: BookingStatus.expired },
      });
      throw new AppError('This booking request has expired.', 409, undefined, {
        code: 'REQUEST_EXPIRED',
      });
    }

    const otherActive = await tx.booking.findFirst({
      where: {
        workerId: profile.id,
        id: { not: bookingId },
        status: { in: ACTIVE_JOB_STATUSES },
      },
      select: { id: true },
    });

    if (otherActive) {
      throw new AppError(
        'You already have an active job. Complete it before accepting another request.',
        409,
        undefined,
        { code: 'WORKER_BUSY' }
      );
    }

    const startCode = generateStartCode();

    const updated = await tx.booking.update({
      where: { id: bookingId },
      data: {
        status: BookingStatus.accepted,
        startCode,
        startCodeAttempts: 0,
        acceptedAt: new Date(),
        agreedPrice: existing.agreedPrice ?? existing.priceMin ?? null,
      },
      include: BOOKING_INCLUDE,
    });

    // Single-active-job rule: worker is automatically marked Busy in the same transaction.
    await tx.workerProfile.update({
      where: { id: profile.id },
      data: { isAvailable: false },
    });

    await tx.message.create({
      data: {
        bookingId,
        senderId: workerUserId,
        type: MessageType.system,
        body: 'Request accepted',
        originalLang: 'en',
        translatedBody: 'درخواست قبول کر لی گئی ہے',
      },
    });

    return sanitizeBookingForRole(updated, Role.worker);
  });
}

async function declineBooking(
  workerUserId,
  bookingId,
  { declineReasonCode = 'other', declineReason } = {}
) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: { id: true },
  });
  if (!profile) {
    throw new AppError('Worker profile not found.', 404);
  }

  const existing = await prisma.booking.findUnique({
    where: { id: bookingId },
    select: { id: true, workerId: true, status: true },
  });
  if (!existing) {
    throw new AppError('Booking not found.', 404);
  }
  if (existing.workerId !== profile.id) {
    throw new AppError('You can only decline bookings assigned to you.', 403);
  }
  if (existing.status !== BookingStatus.pending) {
    throw new AppError(
      `Only pending bookings can be declined (current status: "${existing.status}").`,
      400
    );
  }

  const reasonText =
    typeof declineReason === 'string' && declineReason.trim().length > 0
      ? declineReason.trim()
      : DECLINE_REASON_LABELS[declineReasonCode] || 'Declined by worker';

  const updated = await prisma.booking.update({
    where: { id: bookingId },
    data: {
      status: BookingStatus.declined,
      declineReasonCode,
      declineReason: reasonText,
    },
    include: BOOKING_INCLUDE,
  });

  // Declining never alters rating or trustScore.
  return sanitizeBookingForRole(updated, Role.worker);
}

async function markOnTheWay(workerUserId, bookingId, { etaMinutes = 15 } = {}) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: { id: true },
  });
  if (!profile) throw new AppError('Worker profile not found.', 404);

  const existing = await prisma.booking.findUnique({
    where: { id: bookingId },
    select: { id: true, workerId: true, status: true },
  });
  if (!existing) throw new AppError('Booking not found.', 404);
  if (existing.workerId !== profile.id) {
    throw new AppError('You can only update bookings assigned to you.', 403);
  }
  if (existing.status !== BookingStatus.accepted) {
    throw new AppError(
      `Can only mark on the way from "accepted" (current: "${existing.status}").`,
      400
    );
  }

  const updated = await prisma.booking.update({
    where: { id: bookingId },
    data: {
      status: BookingStatus.on_the_way,
      etaMinutes,
    },
    include: BOOKING_INCLUDE,
  });

  await prisma.message.create({
    data: {
      bookingId,
      senderId: workerUserId,
      type: MessageType.system,
      body: `Worker is on the way (ETA ~${etaMinutes} min)`,
      originalLang: 'en',
      translatedBody: `کاریگر راستے میں ہیں (تقریباً ${etaMinutes} منٹ)`,
    },
  });

  return sanitizeBookingForRole(updated, Role.worker);
}

async function startJobWithCode(workerUserId, bookingId, code) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: { id: true },
  });
  if (!profile) throw new AppError('Worker profile not found.', 404);

  const existing = await prisma.booking.findUnique({
    where: { id: bookingId },
    select: {
      id: true,
      workerId: true,
      status: true,
      startCode: true,
      startCodeAttempts: true,
    },
  });
  if (!existing) throw new AppError('Booking not found.', 404);
  if (existing.workerId !== profile.id) {
    throw new AppError('You can only start bookings assigned to you.', 403);
  }
  if (
    existing.status !== BookingStatus.accepted &&
    existing.status !== BookingStatus.on_the_way
  ) {
    throw new AppError(
      `Cannot start job from "${existing.status}" status.`,
      400
    );
  }
  if (existing.startCodeAttempts >= 5) {
    throw new AppError(
      'Maximum start code attempts (5) reached. Please ask the customer or contact support.',
      429,
      undefined,
      { code: 'START_CODE_LOCKED' }
    );
  }

  if (!existing.startCode || String(code).trim() !== existing.startCode) {
    const nextAttempts = existing.startCodeAttempts + 1;
    await prisma.booking.update({
      where: { id: bookingId },
      data: { startCodeAttempts: nextAttempts },
    });
    const remaining = Math.max(0, 5 - nextAttempts);
    throw new AppError(
      remaining > 0
        ? `Incorrect 4-digit start code. ${remaining} attempt(s) remaining.`
        : 'Incorrect start code. Maximum 5 attempts reached.',
      400,
      undefined,
      { code: 'INVALID_START_CODE', data: { attemptsRemaining: remaining } }
    );
  }

  const updated = await prisma.booking.update({
    where: { id: bookingId },
    data: {
      status: BookingStatus.in_progress,
      startedAt: new Date(),
    },
    include: BOOKING_INCLUDE,
  });

  await prisma.message.create({
    data: {
      bookingId,
      senderId: workerUserId,
      type: MessageType.system,
      body: 'Job started with customer code',
      originalLang: 'en',
      translatedBody: 'گاہک کے کوڈ سے کام شروع ہو گیا ہے',
    },
  });

  return sanitizeBookingForRole(updated, Role.worker);
}

async function completeBooking(
  workerUserId,
  bookingId,
  { cashReceived, completionPhotoUrl } = {}
) {
  return prisma.$transaction(async (tx) => {
    const profile = await tx.workerProfile.findUnique({
      where: { userId: workerUserId },
      select: { id: true, rate: true, jobsCompleted: true },
    });
    if (!profile) throw new AppError('Worker profile not found.', 404);

    const existing = await tx.booking.findUnique({
      where: { id: bookingId },
      select: {
        id: true,
        workerId: true,
        status: true,
        agreedPrice: true,
        scheduledDate: true,
        startedAt: true,
      },
    });
    if (!existing) throw new AppError('Booking not found.', 404);
    if (existing.workerId !== profile.id) {
      throw new AppError('You can only complete bookings assigned to you.', 403);
    }
    if (!ACTIVE_JOB_STATUSES.includes(existing.status)) {
      throw new AppError(
        `Invalid transition: cannot complete booking from "${existing.status}".`,
        400
      );
    }

    const now = new Date();
    const resolvedCash =
      cashReceived !== undefined
        ? cashReceived
        : existing.agreedPrice ?? profile.rate;

    const updated = await tx.booking.update({
      where: { id: bookingId },
      data: {
        status: BookingStatus.completed,
        completedAt: now,
        cashReceived: resolvedCash,
        completionPhotoUrl: completionPhotoUrl || null,
      },
      include: BOOKING_INCLUDE,
    });

    // Recalculate completed jobs & onTimePercent cleanly.
    const completedBookings = await tx.booking.findMany({
      where: { workerId: profile.id, status: BookingStatus.completed },
      select: { scheduledDate: true, startedAt: true, completedAt: true },
    });
    const totalCompleted = Math.max(profile.jobsCompleted + 1, completedBookings.length);
    const onTimeCount = completedBookings.filter((b) => {
      const ref = b.startedAt || b.completedAt;
      if (!ref || !b.scheduledDate) return true;
      return ref.getTime() <= b.scheduledDate.getTime() + 30 * 60 * 1000;
    }).length;
    const onTimePercent =
      completedBookings.length > 0
        ? Math.round((onTimeCount / completedBookings.length) * 100)
        : 100;

    await tx.workerProfile.update({
      where: { id: profile.id },
      data: {
        jobsCompleted: totalCompleted,
        onTimePercent,
      },
    });

    await tx.message.create({
      data: {
        bookingId,
        senderId: workerUserId,
        type: MessageType.system,
        body: `Job completed · Cash Rs ${resolvedCash}`,
        originalLang: 'en',
        translatedBody: `کام مکمل ہو گیا · نقد ${resolvedCash} روپے`,
      },
    });

    return sanitizeBookingForRole(updated, Role.worker);
  });
}

async function cancelCustomerBooking(customerId, bookingId, { reason } = {}) {
  return prisma.$transaction(async (tx) => {
    const existing = await tx.booking.findUnique({
      where: { id: bookingId },
      select: {
        id: true,
        customerId: true,
        workerId: true,
        status: true,
      },
    });

    if (!existing) throw new AppError('Booking not found.', 404);
    if (existing.customerId !== customerId) {
      throw new AppError('You can only cancel your own bookings.', 403);
    }

    const cancellable = [
      BookingStatus.pending,
      BookingStatus.accepted,
      BookingStatus.on_the_way,
    ];
    if (!cancellable.includes(existing.status)) {
      throw new AppError(
        `Bookings in "${existing.status}" state can no longer be cancelled.`,
        400
      );
    }

    const cleanReason =
      typeof reason === 'string' && reason.trim().length > 0
        ? reason.trim()
        : 'Cancelled by customer';

    const updated = await tx.booking.update({
      where: { id: bookingId },
      data: {
        status: BookingStatus.cancelled,
        cancelledAt: new Date(),
        cancelReason: cleanReason,
        declineReason: cleanReason,
      },
      include: BOOKING_INCLUDE,
    });

    // Free worker if this was their active job and they have no other active job.
    if (
      existing.status === BookingStatus.accepted ||
      existing.status === BookingStatus.on_the_way
    ) {
      const otherActive = await tx.booking.findFirst({
        where: {
          workerId: existing.workerId,
          id: { not: bookingId },
          status: { in: ACTIVE_JOB_STATUSES },
        },
        select: { id: true },
      });
      if (!otherActive) {
        await tx.workerProfile.update({
          where: { id: existing.workerId },
          data: { isAvailable: true },
        });
      }
    }

    await tx.message.create({
      data: {
        bookingId,
        senderId: customerId,
        type: MessageType.system,
        body: `Booking cancelled: ${cleanReason}`,
        originalLang: 'en',
        translatedBody: `بکنگ منسوخ کر دی گئی: ${cleanReason}`,
      },
    });

    return updated;
  });
}

async function createPriceOffer(user, bookingId, amount) {
  const booking = await prisma.booking.findUnique({
    where: { id: bookingId },
    include: {
      worker: { select: { id: true, userId: true, rate: true } },
    },
  });
  if (!booking) throw new AppError('Booking not found.', 404);

  const isCustomer = booking.customerId === user.id;
  const isWorker = booking.worker.userId === user.id;
  if (!isCustomer && !isWorker) {
    throw new AppError('Only booking participants can propose price offers.', 403);
  }
  if (
    [BookingStatus.completed, BookingStatus.declined, BookingStatus.cancelled, BookingStatus.expired].includes(
      booking.status
    )
  ) {
    throw new AppError('Cannot propose offers on a closed booking.', 400);
  }

  const proposedByRole = isWorker ? Role.worker : Role.customer;

  const result = await prisma.$transaction(async (tx) => {
    await tx.priceOffer.updateMany({
      where: { bookingId, status: OfferStatus.pending },
      data: { status: OfferStatus.countered },
    });

    const offer = await tx.priceOffer.create({
      data: {
        bookingId,
        proposedByRole,
        amount,
        status: OfferStatus.pending,
      },
    });

    const message = await tx.message.create({
      data: {
        bookingId,
        senderId: user.id,
        type: MessageType.offer,
        body: `Proposed price: Rs ${amount}`,
        originalLang: 'en',
        translatedBody: `مجوزہ قیمت: ${amount} روپے`,
        offerId: offer.id,
      },
      include: {
        offer: true,
        sender: { select: { id: true, name: true, role: true } },
      },
    });

    return { offer, message };
  });

  // Flag price > 40% above fair range for Admin A4 review.
  const maxFair = booking.priceMax || Math.round((booking.worker.rate || 1000) * 1.5);
  if (maxFair > 0 && amount > Math.round(maxFair * 1.4)) {
    await prisma.reviewFlag.create({
      data: {
        bookingId: booking.id,
        workerId: booking.workerId,
        type: FlagType.price_too_high,
        severity: amount > maxFair * 2 ? FlagSeverity.high : FlagSeverity.medium,
        reason: `Proposed offer Rs ${amount} is more than 40% above fair range (up to Rs ${maxFair}).`,
        status: FlagStatus.open,
      },
    });
  }

  return result;
}

async function respondToOffer(user, offerId, action) {
  const offer = await prisma.priceOffer.findUnique({
    where: { id: offerId },
    include: {
      booking: {
        include: { worker: { select: { id: true, userId: true } } },
      },
    },
  });

  if (!offer) throw new AppError('Price offer not found.', 404);

  const isCustomer = offer.booking.customerId === user.id;
  const isWorker = offer.booking.worker.userId === user.id;
  if (!isCustomer && !isWorker) {
    throw new AppError('Only booking participants can respond to offers.', 403);
  }
  if (offer.status !== OfferStatus.pending) {
    throw new AppError(`Offer has already been ${offer.status}.`, 409);
  }

  const callerRole = isWorker ? Role.worker : Role.customer;
  if (action === 'accept' && offer.proposedByRole === callerRole) {
    throw new AppError('You cannot accept your own price offer.', 400);
  }

  const nextStatus =
    action === 'accept' ? OfferStatus.accepted : OfferStatus.rejected;

  return prisma.$transaction(async (tx) => {
    const updatedOffer = await tx.priceOffer.update({
      where: { id: offerId },
      data: { status: nextStatus },
    });

    let updatedBooking = null;
    if (nextStatus === OfferStatus.accepted) {
      updatedBooking = await tx.booking.update({
        where: { id: offer.bookingId },
        data: { agreedPrice: offer.amount },
        include: BOOKING_INCLUDE,
      });

      await tx.message.create({
        data: {
          bookingId: offer.bookingId,
          senderId: user.id,
          type: MessageType.system,
          body: `Agreed price confirmed: Rs ${offer.amount}`,
          originalLang: 'en',
          translatedBody: `طے شدہ قیمت: ${offer.amount} روپے`,
        },
      });
    }

    return { offer: updatedOffer, booking: updatedBooking };
  });
}

// Backward-compatible wrapper for PATCH /bookings/:id/status
async function updateBookingStatus(
  workerUserId,
  bookingId,
  nextStatus,
  { declineReason, declineReasonCode, etaMinutes, cashReceived } = {}
) {
  if (nextStatus === BookingStatus.accepted) {
    return acceptBooking(workerUserId, bookingId);
  }
  if (nextStatus === BookingStatus.declined) {
    return declineBooking(workerUserId, bookingId, {
      declineReasonCode,
      declineReason,
    });
  }
  if (nextStatus === BookingStatus.on_the_way) {
    return markOnTheWay(workerUserId, bookingId, { etaMinutes });
  }
  if (nextStatus === BookingStatus.completed) {
    return completeBooking(workerUserId, bookingId, { cashReceived });
  }
  throw new AppError(
    `Use POST /bookings/${bookingId}/start with the 4-digit start code to start a job.`,
    400
  );
}

module.exports = {
  ACTIVE_JOB_STATUSES,
  expireStalePendingBookings,
  createBooking,
  listCustomerBookings,
  listIncomingWorkerBookings,
  getBookingById,
  acceptBooking,
  declineBooking,
  markOnTheWay,
  startJobWithCode,
  completeBooking,
  cancelCustomerBooking,
  createPriceOffer,
  respondToOffer,
  updateBookingStatus,
};
