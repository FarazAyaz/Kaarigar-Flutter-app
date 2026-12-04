const { BookingStatus, FlagSeverity, FlagStatus, FlagType } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');
const aiService = require('./ai/aiService');

async function recalculateWorkerTrustScore(workerId) {
  const worker = await prisma.workerProfile.findUnique({
    where: { id: workerId },
    include: {
      reviews: { where: { isHidden: false }, select: { rating: true } },
      reviewFlags: { where: { status: FlagStatus.open }, select: { id: true } },
    },
  });
  if (!worker) return;

  const revCount = worker.reviews.length;
  const avg =
    revCount > 0
      ? worker.reviews.reduce((s, r) => s + r.rating, 0) / revCount
      : 4.0;
  const verifiedBonus = worker.isVerified ? 25 : 0;
  const ratingScore = Math.round((avg / 5) * 45);
  const jobsScore = Math.min(20, Math.round((worker.jobsCompleted || 0) * 1.2));
  const onTimeScore = Math.round(((worker.onTimePercent ?? 90) / 100) * 10);
  const flagPenalty = Math.min(25, worker.reviewFlags.length * 8);

  const trustScore = Math.max(
    10,
    Math.min(100, verifiedBonus + ratingScore + jobsScore + onTimeScore - flagPenalty)
  );

  await prisma.workerProfile.update({
    where: { id: workerId },
    data: {
      trustScore,
      aiReviewSummaryAt: null, // invalidate cached AI summary on new review
    },
  });
}

async function createReview(
  customerId,
  {
    bookingId,
    rating,
    comment,
    qualityRating,
    punctualityRating,
    priceRating,
    behaviourRating,
    tags = [],
    voiceFile = null,
  }
) {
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

  let voiceUrl = null;
  let voiceTranscript = null;
  if (voiceFile) {
    voiceUrl = `/uploads/voice/${voiceFile.filename}`;
    try {
      const tx = await aiService.transcribeAudio({
        filePath: voiceFile.path,
        mimeType: voiceFile.mimetype,
        userId: customerId,
      });
      voiceTranscript = tx?.transcript || null;
    } catch (_) {
      voiceTranscript = null;
    }
  }

  // Burst detection: count reviews submitted by this customer in last 15 minutes
  const fifteenMinsAgo = new Date(Date.now() - 15 * 60 * 1000);
  const recentBurstCount = await prisma.review.count({
    where: {
      customerId,
      createdAt: { gte: fifteenMinsAgo },
    },
  });

  const analysis = await aiService.analyzeReviewSubmission({
    comment,
    rating,
    voiceTranscript: voiceTranscript || '',
    recentBurstCount: recentBurstCount + 1,
  });

  const review = await prisma.review.create({
    data: {
      bookingId: booking.id,
      customerId,
      workerId: booking.workerId,
      rating,
      comment,
      qualityRating: qualityRating ?? rating,
      punctualityRating: punctualityRating ?? rating,
      priceRating: priceRating ?? rating,
      behaviourRating: behaviourRating ?? rating,
      tags: Array.isArray(tags) ? tags.slice(0, 6) : [],
      voiceUrl,
      voiceTranscript,
      aiSentiment: analysis.sentiment || 'neutral',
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

  // Create ReviewFlag rows if AI / rules flagged abusive language or spam
  for (const flag of analysis.flags || []) {
    const type =
      flag.type === 'abusive_voice'
        ? FlagType.abusive_voice
        : flag.type === 'fake_review'
        ? FlagType.fake_review
        : FlagType.other;
    const severity =
      flag.severity === 'high'
        ? FlagSeverity.high
        : flag.severity === 'low'
        ? FlagSeverity.low
        : FlagSeverity.medium;

    await prisma.reviewFlag.create({
      data: {
        reviewId: review.id,
        bookingId: booking.id,
        workerId: booking.workerId,
        type,
        severity,
        reason: flag.reason,
        status: FlagStatus.open,
      },
    });
  }

  await recalculateWorkerTrustScore(booking.workerId);

  return review;
}

async function getWorkerReceivedReviews(workerUserId) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId: workerUserId },
    select: {
      id: true,
      isVerified: true,
      aiReviewSummary: true,
      trustScore: true,
    },
  });

  if (!profile) {
    return {
      avgRating: 0,
      reviewCount: 0,
      distribution: { 5: 0, 4: 0, 3: 0, 2: 0, 1: 0 },
      aspectAverages: { quality: 0, punctuality: 0, price: 0, behaviour: 0 },
      aiReviewSummary: null,
      trustScore: 70,
      reviews: [],
    };
  }

  const reviews = await prisma.review.findMany({
    where: { workerId: profile.id, isHidden: false },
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
  let qSum = 0;
  let pSum = 0;
  let prSum = 0;
  let bSum = 0;

  for (const rev of reviews) {
    totalRating += rev.rating;
    qSum += rev.qualityRating ?? rev.rating;
    pSum += rev.punctualityRating ?? rev.rating;
    prSum += rev.priceRating ?? rev.rating;
    bSum += rev.behaviourRating ?? rev.rating;
    if (distribution[rev.rating] !== undefined) {
      distribution[rev.rating] += 1;
    }
  }

  const reviewCount = reviews.length;
  const avgRating =
    reviewCount > 0 ? Number((totalRating / reviewCount).toFixed(1)) : 0;
  const avgOf = (s) => (reviewCount > 0 ? Number((s / reviewCount).toFixed(1)) : 0);

  return {
    avgRating,
    reviewCount,
    distribution,
    aspectAverages: {
      quality: avgOf(qSum),
      punctuality: avgOf(pSum),
      price: avgOf(prSum),
      behaviour: avgOf(bSum),
    },
    aiReviewSummary: profile.aiReviewSummary,
    trustScore: profile.trustScore,
    reviews,
  };
}

module.exports = {
  createReview,
  getWorkerReceivedReviews,
  recalculateWorkerTrustScore,
};
