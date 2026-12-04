const {
  Role,
  BookingStatus,
  VerificationStatus,
  ComplaintStatus,
  FlagStatus,
  MessageType,
} = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');
const { recalculateWorkerTrustScore } = require('./review.service');

const ACTIVE_BOOKING_STATUSES = [
  BookingStatus.accepted,
  BookingStatus.on_the_way,
  BookingStatus.in_progress,
];

const VERIFICATION_INCLUDE = {
  worker: {
    include: {
      user: {
        select: {
          id: true,
          name: true,
          email: true,
          phone: true,
          createdAt: true,
        },
      },
    },
  },
};

async function getPlatformStats() {
  const [
    totalUsers,
    totalCustomers,
    totalWorkers,
    verifiedWorkers,
    pendingVerifications,
    totalBookings,
    openComplaints,
    recentVerifications,
    recentBookings,
    recentComplaints,
    bookingsByCategoryRaw,
  ] = await Promise.all([
    prisma.user.count(),
    prisma.user.count({ where: { role: Role.customer } }),
    prisma.workerProfile.count(),
    prisma.workerProfile.count({ where: { isVerified: true } }),
    prisma.verificationRequest.count({
      where: { status: VerificationStatus.pending },
    }),
    prisma.booking.count(),
    prisma.complaint.count({ where: { status: ComplaintStatus.open } }),
    prisma.verificationRequest.findMany({
      orderBy: { createdAt: 'desc' },
      take: 6,
      include: {
        worker: {
          select: {
            category: true,
            area: true,
            user: { select: { name: true } },
          },
        },
      },
    }),
    prisma.booking.findMany({
      orderBy: { createdAt: 'desc' },
      take: 4,
      include: {
        customer: { select: { name: true } },
        worker: { select: { user: { select: { name: true } } } },
      },
    }),
    prisma.complaint.findMany({
      orderBy: { createdAt: 'desc' },
      take: 4,
      include: {
        customer: { select: { name: true } },
        worker: { select: { user: { select: { name: true } } } },
      },
    }),
    prisma.booking.groupBy({
      by: ['category'],
      _count: { id: true },
    }),
  ]);

  const bookingsByCategory = {
    electrician: 0,
    plumber: 0,
    ac: 0,
    carpenter: 0,
    mechanic: 0,
    painter: 0,
  };
  for (const row of bookingsByCategoryRaw) {
    if (row.category in bookingsByCategory) {
      bookingsByCategory[row.category] = row._count.id;
    }
  }

  const recentActivity = [
    ...recentVerifications.map((item) => ({
      id: item.id,
      type: 'verification',
      title: `${item.worker.user.name} · ${item.worker.category}`,
      subtitle: `Verification ${item.status} (${item.worker.area})`,
      status: item.status,
      referenceId: item.id,
      createdAt: item.createdAt,
    })),
    ...recentBookings.map((item) => ({
      id: item.id,
      type: 'booking',
      title: `${item.customer.name} booked ${item.worker.user.name}`,
      subtitle: `${item.category} · ${item.status}`,
      status: item.status,
      referenceId: item.id,
      createdAt: item.createdAt,
    })),
    ...recentComplaints.map((item) => ({
      id: item.id,
      type: 'complaint',
      title: `Complaint by ${item.customer.name}`,
      subtitle: `Against ${item.worker.user.name} · ${item.status}`,
      status: item.status,
      referenceId: item.id,
      createdAt: item.createdAt,
    })),
  ]
    .sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt))
    .slice(0, 8);

  return {
    totalUsers,
    totalCustomers,
    totalWorkers,
    verifiedWorkers,
    pendingVerifications,
    totalBookings,
    openComplaints,
    bookingsByCategory,
    recentActivity,
  };
}

/**
 * A1 — Rich Overview: stat cards, 7-day bookings by trade, live worker status
 * (free/busy/offline), double-booking invariant check, recent bookings & AI alerts.
 */
async function getAdminOverview() {
  const startOfToday = new Date();
  startOfToday.setHours(0, 0, 0, 0);
  const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

  const [
    workers,
    activeBookings,
    bookingsToday,
    recentWeekBookings,
    recentBookings,
    reviewAgg,
    openFlags,
    pendingVerifications,
    openComplaints,
  ] = await Promise.all([
    prisma.workerProfile.findMany({
      select: {
        id: true,
        isVerified: true,
        isAvailable: true,
        isSuspended: true,
      },
    }),
    prisma.booking.findMany({
      where: { status: { in: ACTIVE_BOOKING_STATUSES } },
      select: { workerId: true },
    }),
    prisma.booking.count({
      where: { createdAt: { gte: startOfToday } },
    }),
    prisma.booking.findMany({
      where: { createdAt: { gte: sevenDaysAgo } },
      select: { category: true, createdAt: true },
    }),
    prisma.booking.findMany({
      orderBy: { createdAt: 'desc' },
      take: 6,
      include: {
        customer: { select: { name: true } },
        worker: {
          select: {
            rate: true,
            user: { select: { name: true } },
          },
        },
      },
    }),
    prisma.review.aggregate({
      where: { isHidden: false },
      _avg: { rating: true },
      _count: { id: true },
    }),
    prisma.reviewFlag.findMany({
      where: { status: FlagStatus.open },
      orderBy: { createdAt: 'desc' },
      take: 6,
    }),
    prisma.verificationRequest.count({
      where: { status: VerificationStatus.pending },
    }),
    prisma.complaint.count({ where: { status: ComplaintStatus.open } }),
  ]);

  const activeByWorker = new Map();
  for (const b of activeBookings) {
    activeByWorker.set(b.workerId, (activeByWorker.get(b.workerId) || 0) + 1);
  }
  let doubleBookingCount = 0;
  for (const count of activeByWorker.values()) {
    if (count > 1) doubleBookingCount += 1;
  }

  let freeWorkers = 0;
  let busyWorkers = 0;
  let offlineWorkers = 0;
  for (const w of workers) {
    if (activeByWorker.has(w.id)) {
      busyWorkers += 1;
    } else if (w.isVerified && !w.isSuspended && w.isAvailable) {
      freeWorkers += 1;
    } else {
      offlineWorkers += 1;
    }
  }

  // Build 7-day stacked trade series (Mon..Sun or last 7 days)
  const dayLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const weeklySeries = [];
  for (let i = 6; i >= 0; i -= 1) {
    const d = new Date(Date.now() - i * 24 * 60 * 60 * 1000);
    const key = d.toISOString().slice(0, 10);
    weeklySeries.push({
      date: key,
      label: dayLabels[d.getDay()],
      electrician: 0,
      plumber: 0,
      ac: 0,
      other: 0,
    });
  }
  const byDate = new Map(weeklySeries.map((s) => [s.date, s]));
  for (const b of recentWeekBookings) {
    const key = new Date(b.createdAt).toISOString().slice(0, 10);
    const bucket = byDate.get(key);
    if (!bucket) continue;
    if (b.category === 'electrician') bucket.electrician += 1;
    else if (b.category === 'plumber') bucket.plumber += 1;
    else if (b.category === 'ac') bucket.ac += 1;
    else bucket.other += 1;
  }

  return {
    workersOnline: freeWorkers + busyWorkers,
    freeWorkers,
    busyWorkers,
    offlineWorkers,
    totalWorkers: workers.length,
    bookingsToday,
    avgRating: reviewAgg._avg.rating
      ? Number(reviewAgg._avg.rating.toFixed(1))
      : 0,
    totalReviews: reviewAgg._count.id,
    pendingVerifications,
    openFlagsCount: openFlags.length,
    openComplaints,
    doubleBookingCount,
    weeklyByTrade: weeklySeries,
    recentBookings: recentBookings.map((b) => ({
      id: b.id,
      customerName: b.customer.name,
      workerName: b.worker.user.name,
      category: b.category,
      status: b.status,
      price: b.agreedPrice ?? b.cashReceived ?? b.worker.rate,
      createdAt: b.createdAt,
    })),
    aiAlerts: openFlags.map((f) => ({
      id: f.id,
      type: f.type,
      severity: f.severity,
      reason: f.reason,
      createdAt: f.createdAt,
    })),
  };
}

async function listWorkers({ status, tab, q } = {}) {
  const workers = await prisma.workerProfile.findMany({
    include: {
      user: {
        select: {
          id: true,
          name: true,
          email: true,
          phone: true,
          createdAt: true,
        },
      },
      reviews: { where: { isHidden: false }, select: { rating: true } },
      bookings: {
        where: { status: { in: ACTIVE_BOOKING_STATUSES } },
        select: { id: true },
      },
      verificationRequests: {
        orderBy: { createdAt: 'desc' },
        take: 1,
      },
    },
    orderBy: [{ isVerified: 'asc' }, { user: { createdAt: 'desc' } }],
  });

  let enriched = workers.map((w) => {
    const latest = w.verificationRequests[0] || null;
    const verificationStatus = w.isVerified
      ? 'verified'
      : latest?.status || 'not_submitted';
    const reviewCount = w.reviews.length;
    const avgRating =
      reviewCount > 0
        ? Number(
            (w.reviews.reduce((s, r) => s + r.rating, 0) / reviewCount).toFixed(1)
          )
        : 0;
    const hasActiveJob = w.bookings.length > 0;
    const liveStatus = w.isSuspended
      ? 'suspended'
      : !w.isVerified
      ? 'pending'
      : hasActiveJob
      ? 'busy'
      : w.isAvailable
      ? 'free'
      : 'offline';

    return {
      id: w.id,
      userId: w.userId,
      name: w.user.name,
      email: w.user.email,
      phone: w.user.phone,
      category: w.category,
      area: w.area,
      rate: w.rate,
      skills: w.skills,
      bio: w.bio,
      isVerified: w.isVerified,
      isAvailable: w.isAvailable,
      isSuspended: w.isSuspended,
      liveStatus,
      trustScore: w.trustScore,
      jobsCompleted: w.jobsCompleted,
      verificationStatus,
      latestVerificationId: latest?.id || null,
      avgRating,
      reviewCount,
      createdAt: w.user.createdAt,
    };
  });

  if (q && q.trim()) {
    const needle = q.trim().toLowerCase();
    enriched = enriched.filter(
      (w) =>
        w.name.toLowerCase().includes(needle) ||
        w.category.toLowerCase().includes(needle) ||
        w.area.toLowerCase().includes(needle) ||
        w.phone.toLowerCase().includes(needle)
    );
  }

  const activeTab = (tab || '').toLowerCase();
  if (activeTab === 'waiting') {
    return enriched.filter((w) => !w.isVerified && !w.isSuspended);
  }
  if (activeTab === 'free') {
    return enriched.filter((w) => w.liveStatus === 'free');
  }
  if (activeTab === 'busy') {
    return enriched.filter((w) => w.liveStatus === 'busy');
  }
  if (activeTab === 'suspended') {
    return enriched.filter((w) => w.isSuspended);
  }

  if (status && status !== 'all') {
    return enriched.filter((w) => w.verificationStatus === status.toLowerCase());
  }
  return enriched;
}

async function setWorkerSuspended(workerId, suspended) {
  const existing = await prisma.workerProfile.findUnique({
    where: { id: workerId },
  });
  if (!existing) {
    throw new AppError('Worker profile not found.', 404);
  }
  return prisma.workerProfile.update({
    where: { id: workerId },
    data: {
      isSuspended: suspended,
      ...(suspended ? { isAvailable: false } : {}),
    },
    include: {
      user: { select: { id: true, name: true, email: true, phone: true } },
    },
  });
}

async function listAdminBookings({ status, category, q, page = 1, limit = 25 } = {}) {
  const where = {};
  if (status && status !== 'all') where.status = status;
  if (category && category !== 'all') where.category = category;

  const [rows, statusGroups] = await Promise.all([
    prisma.booking.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: limit,
      skip: (Math.max(1, Number(page)) - 1) * limit,
      include: {
        customer: { select: { id: true, name: true, phone: true } },
        worker: {
          include: {
            user: { select: { id: true, name: true, phone: true } },
            bookings: {
              where: { status: { in: ACTIVE_BOOKING_STATUSES } },
              select: { id: true },
            },
          },
        },
      },
    }),
    prisma.booking.groupBy({
      by: ['status'],
      _count: { id: true },
    }),
  ]);

  const counts = {};
  for (const g of statusGroups) {
    counts[g.status] = g._count.id;
  }

  let items = rows.map((b) => {
    const workerBusy = b.worker.bookings.length > 0;
    const workerLive = b.worker.isSuspended
      ? 'suspended'
      : workerBusy
      ? 'busy'
      : b.worker.isAvailable
      ? 'free'
      : 'offline';

    return {
      id: b.id,
      category: b.category,
      description: b.description,
      address: b.address,
      status: b.status,
      urgency: b.urgency,
      agreedPrice: b.agreedPrice ?? b.cashReceived ?? b.worker.rate,
      customerName: b.customer.name,
      workerName: b.worker.user.name,
      workerLiveStatus: workerLive,
      startedAt: b.startedAt,
      createdAt: b.createdAt,
    };
  });

  if (q && q.trim()) {
    const needle = q.trim().toLowerCase();
    items = items.filter(
      (i) =>
        i.customerName.toLowerCase().includes(needle) ||
        i.workerName.toLowerCase().includes(needle) ||
        i.description.toLowerCase().includes(needle)
    );
  }

  return { bookings: items, counts };
}

async function listFlags({ status, type } = {}) {
  const where = {};
  if (status && status !== 'all') where.status = status;
  if (type && type !== 'all') where.type = type;

  const flags = await prisma.reviewFlag.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    take: 50,
    include: {
      review: {
        include: {
          customer: { select: { id: true, name: true } },
        },
      },
      worker: {
        include: {
          user: { select: { id: true, name: true } },
        },
      },
      booking: {
        select: { id: true, description: true, agreedPrice: true },
      },
    },
  });

  return flags.map((f) => ({
    id: f.id,
    type: f.type,
    severity: f.severity,
    reason: f.reason,
    status: f.status,
    adminRemark: f.adminRemark,
    reviewId: f.reviewId,
    reviewComment: f.review?.comment || null,
    reviewRating: f.review?.rating || null,
    customerName: f.review?.customer?.name || null,
    workerName: f.worker?.user?.name || null,
    bookingId: f.bookingId,
    createdAt: f.createdAt,
  }));
}

async function resolveFlag(flagId, adminUserId, { action, remark }) {
  const flag = await prisma.reviewFlag.findUnique({ where: { id: flagId } });
  if (!flag) {
    throw new AppError('Flag record not found.', 404);
  }

  const nextStatus =
    action === 'remove'
      ? FlagStatus.removed
      : action === 'message'
      ? FlagStatus.messaged
      : FlagStatus.kept;

  const updated = await prisma.reviewFlag.update({
    where: { id: flagId },
    data: {
      status: nextStatus,
      adminId: adminUserId,
      adminRemark: remark || `Admin action: ${action}`,
    },
  });

  if (action === 'remove' && flag.reviewId) {
    await prisma.review.update({
      where: { id: flag.reviewId },
      data: { isHidden: true },
    });
    if (flag.workerId) {
      await recalculateWorkerTrustScore(flag.workerId);
    }
  }

  if (action === 'message' && flag.bookingId) {
    await prisma.message.create({
      data: {
        bookingId: flag.bookingId,
        senderId: adminUserId,
        type: MessageType.system,
        body:
          remark ||
          'Kaarigar Admin notice: Please keep pricing and reviews fair and respectful.',
      },
    });
  }

  return updated;
}

async function getTrustSummary() {
  const weekAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);
  const [workers, reviewsThisWeek, flaggedThisWeek] = await Promise.all([
    prisma.workerProfile.findMany({ select: { trustScore: true } }),
    prisma.review.count({ where: { createdAt: { gte: weekAgo } } }),
    prisma.reviewFlag.count({ where: { createdAt: { gte: weekAgo } } }),
  ]);

  const buckets = { high90Plus: 0, good70To89: 0, watchUnder70: 0 };
  for (const w of workers) {
    if (w.trustScore >= 90) buckets.high90Plus += 1;
    else if (w.trustScore >= 70) buckets.good70To89 += 1;
    else buckets.watchUnder70 += 1;
  }

  return {
    distribution: buckets,
    reviewsThisWeek,
    autoApproved: Math.max(0, reviewsThisWeek - flaggedThisWeek),
    flaggedForAdmin: flaggedThisWeek,
  };
}

async function listVerifications({ status } = {}) {
  const where = {};
  if (status && status !== 'all') {
    where.status = status;
  }

  return prisma.verificationRequest.findMany({
    where,
    include: VERIFICATION_INCLUDE,
    orderBy: [{ createdAt: 'desc' }],
  });
}

async function getVerificationById(id) {
  const request = await prisma.verificationRequest.findUnique({
    where: { id },
    include: VERIFICATION_INCLUDE,
  });

  if (!request) {
    throw new AppError('Verification request not found.', 404);
  }

  return request;
}

async function reviewVerification(id, { status, adminRemark }) {
  return prisma.$transaction(async (tx) => {
    const existing = await tx.verificationRequest.findUnique({
      where: { id },
      select: {
        id: true,
        workerId: true,
        status: true,
      },
    });

    if (!existing) {
      throw new AppError('Verification request not found.', 404);
    }

    if (existing.status !== VerificationStatus.pending) {
      throw new AppError(
        `This verification request has already been ${existing.status}.`,
        409
      );
    }

    const cleanRemark =
      adminRemark && adminRemark.trim().length > 0
        ? adminRemark.trim()
        : status === VerificationStatus.approved
          ? 'Identity and skills verified by admin.'
          : null;

    const updatedVerification = await tx.verificationRequest.update({
      where: { id },
      data: {
        status,
        adminRemark: cleanRemark,
      },
      include: VERIFICATION_INCLUDE,
    });

    await tx.workerProfile.update({
      where: { id: existing.workerId },
      data: {
        isVerified: status === VerificationStatus.approved,
      },
    });

    updatedVerification.worker.isVerified = status === VerificationStatus.approved;
    return updatedVerification;
  });
}

module.exports = {
  getPlatformStats,
  getAdminOverview,
  listWorkers,
  setWorkerSuspended,
  listAdminBookings,
  listFlags,
  resolveFlag,
  getTrustSummary,
  listVerifications,
  getVerificationById,
  reviewVerification,
};
