const { BookingStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

async function createReview(customerId, { bookingId, rating, comment }) {
  const booking = await prisma.booking.findUnique({
    where: { id: bookingId },
    include: {
      review: { select: { id: true } },
    },
  });

  if (!booking) {
    throw new AppError('Booking not found.', 404);
  }

  if (booking.customerId !== customerId) {
    throw new AppError('You can only review your own bookings.', 403);
  }

  if (booking.status !== BookingStatus.completed) {
    throw new AppError(
      'You can only leave a review after the booking is marked Completed.',
      400
    );
  }

  if (booking.review) {
    throw new AppError('You have already submitted a review for this booking.', 409);
  }

  const review = await prisma.review.create({
    data: {
      bookingId: booking.id,
      customerId,
      workerId: booking.workerId,
      rating,
      comment,
    },
    include: {
      customer: {
        select: { id: true, name: true },
      },
      worker: {
        select: {
          id: true,
          category: true,
          user: { select: { id: true, name: true } },
        },
      },
    },
  });

  return review;
}

async function getWorkerReceivedReviews(workerUserId) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: { id: true, isVerified: true },
  });

  if (!profile) {
    return {
      avgRating: 0,
      reviewCount: 0,
      distribution: { 5: 0, 4: 0, 3: 0, 2: 0, 1: 0 },
      reviews: [],
    };
  }

  const reviews = await prisma.review.findMany({
    where: { workerId: profile.id },
    orderBy: { createdAt: 'desc' },
    include: {
      customer: {
        select: { id: true, name: true },
      },
      booking: {
        select: {
          id: true,
          category: true,
          scheduledDate: true,
        },
      },
    },
  });

  const distribution = { 5: 0, 4: 0, 3: 0, 2: 0, 1: 0 };
  let totalRating = 0;
  for (const rev of reviews) {
    totalRating += rev.rating;
    if (distribution[rev.rating] !== undefined) {
      distribution[rev.rating] += 1;
    }
  }

  const reviewCount = reviews.length;
  const avgRating =
    reviewCount > 0 ? Number((totalRating / reviewCount).toFixed(1)) : 0;

  return {
    avgRating,
    reviewCount,
    distribution,
    reviews,
  };
}

module.exports = {
  createReview,
  getWorkerReceivedReviews,
};
