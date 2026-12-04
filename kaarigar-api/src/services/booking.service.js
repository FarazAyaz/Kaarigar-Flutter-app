const { BookingStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

const BOOKING_INCLUDE = {
  customer: {
    select: {
      id: true,
      name: true,
      email: true,
      phone: true,
    },
  },
  worker: {
    include: {
      user: {
        select: {
          id: true,
          name: true,
          phone: true,
        },
      },
    },
  },
  review: {
    select: {
      id: true,
      rating: true,
      comment: true,
      createdAt: true,
    },
  },
};

const ALLOWED_TRANSITIONS = {
  [BookingStatus.pending]: new Set([
    BookingStatus.accepted,
    BookingStatus.declined,
  ]),
  [BookingStatus.accepted]: new Set([BookingStatus.completed]),
  [BookingStatus.completed]: new Set(),
  [BookingStatus.declined]: new Set(),
};

async function createBooking(customerId, { workerId, description, address, scheduledDate }) {
  const worker = await prisma.workerProfile.findUnique({
    where: { id: workerId },
    select: {
      id: true,
      userId: true,
      category: true,
      isVerified: true,
    },
  });

  if (!worker) {
    throw new AppError('Selected worker was not found.', 404);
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

  const booking = await prisma.booking.create({
    data: {
      customerId,
      workerId: worker.id,
      category: worker.category,
      description,
      address,
      scheduledDate,
      status: BookingStatus.pending,
    },
    include: BOOKING_INCLUDE,
  });

  return booking;
}

async function listCustomerBookings(customerId, { status } = {}) {
  const where = { customerId };
  if (status && status !== 'all') {
    where.status = status;
  }

  return prisma.booking.findMany({
    where,
    include: BOOKING_INCLUDE,
    orderBy: { createdAt: 'desc' },
  });
}

async function listIncomingWorkerBookings(workerUserId, { status } = {}) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: { id: true },
  });

  if (!profile) {
    return [];
  }

  const where = { workerId: profile.id };
  if (status && status !== 'all') {
    where.status = status;
  }

  return prisma.booking.findMany({
    where,
    include: BOOKING_INCLUDE,
    orderBy: { createdAt: 'desc' },
  });
}

async function getBookingById(user, bookingId) {
  const booking = await prisma.booking.findUnique({
    where: { id: bookingId },
    include: BOOKING_INCLUDE,
  });

  if (!booking) {
    throw new AppError('Booking not found.', 404);
  }

  const isCustomer = booking.customerId === user.id;
  const isWorker = booking.worker?.userId === user.id;
  const isAdmin = user.role === 'admin';
  if (!isCustomer && !isWorker && !isAdmin) {
    throw new AppError('You do not have access to this booking.', 403);
  }

  return booking;
}

async function cancelCustomerBooking(customerId, bookingId) {
  const existing = await prisma.booking.findUnique({
    where: { id: bookingId },
    select: {
      id: true,
      customerId: true,
      status: true,
    },
  });

  if (!existing) {
    throw new AppError('Booking not found.', 404);
  }

  if (existing.customerId !== customerId) {
    throw new AppError('You can only cancel your own bookings.', 403);
  }

  if (existing.status !== BookingStatus.pending) {
    throw new AppError(
      'Only pending bookings can be cancelled before acceptance.',
      400
    );
  }

  return prisma.booking.update({
    where: { id: bookingId },
    data: {
      status: BookingStatus.declined,
      declineReason: 'Cancelled by customer',
    },
    include: BOOKING_INCLUDE,
  });
}

async function updateBookingStatus(
  workerUserId,
  bookingId,
  nextStatus,
  declineReason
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
    select: {
      id: true,
      workerId: true,
      status: true,
    },
  });

  if (!existing) {
    throw new AppError('Booking not found.', 404);
  }

  if (existing.workerId !== profile.id) {
    throw new AppError('You can only update bookings assigned to you.', 403);
  }

  const allowed = ALLOWED_TRANSITIONS[existing.status] || new Set();
  if (!allowed.has(nextStatus)) {
    throw new AppError(
      `Invalid status transition from "${existing.status}" to "${nextStatus}".`,
      400
    );
  }

  const cleanReason =
    nextStatus === BookingStatus.declined &&
    typeof declineReason === 'string' &&
    declineReason.trim().length > 0
      ? declineReason.trim()
      : undefined;

  const updated = await prisma.booking.update({
    where: { id: bookingId },
    data: {
      status: nextStatus,
      ...(cleanReason ? { declineReason: cleanReason } : {}),
    },
    include: BOOKING_INCLUDE,
  });

  return updated;
}

module.exports = {
  createBooking,
  listCustomerBookings,
  listIncomingWorkerBookings,
  getBookingById,
  cancelCustomerBooking,
  updateBookingStatus,
};
