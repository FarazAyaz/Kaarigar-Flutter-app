const { BookingStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');
const { calculateAreaDistanceKm, estimateEtaMinutes } = require('../utils/areaGeo');

const ACTIVE_JOB_STATUSES = [
  BookingStatus.accepted,
  BookingStatus.on_the_way,
  BookingStatus.in_progress,
];

function computeRatingStats(reviews) {
  const visible = reviews.filter((r) => !r.isHidden);
  const reviewCount = visible.length;
  const avgRating =
    reviewCount > 0
      ? Number(
          (
            visible.reduce((sum, r) => sum + r.rating, 0) / reviewCount
          ).toFixed(1)
        )
      : 0;
  return { avgRating, reviewCount };
}

async function listWorkers(filters = {}) {
  const {
    category,
    area,
    fromArea,
    q,
    verified,
    availableNow,
    maxDistanceKm,
    minRating,
    maxRate,
    sort,
    page = 1,
    limit = 10,
  } = filters;

  const where = { isSuspended: false };
  if (category) where.category = category;
  if (typeof verified === 'boolean') where.isVerified = verified;
  if (availableNow === true) {
    where.isAvailable = true;
    where.isVerified = true;
  }
  if (area && !maxDistanceKm) {
    where.area = { contains: area, mode: 'insensitive' };
  }
  if (typeof maxRate === 'number') {
    where.rate = { lte: maxRate };
  }

  const records = await prisma.workerProfile.findMany({
    where,
    include: {
      user: {
        select: {
          id: true,
          name: true,
          phone: true,
        },
      },
      reviews: {
        select: { rating: true, isHidden: true },
      },
      bookings: {
        where: {
          status: { in: [...ACTIVE_JOB_STATUSES, BookingStatus.completed] },
        },
        select: { id: true, status: true },
      },
    },
  });

  const referenceArea = fromArea || area || 'G-10';
  const queryLower = q ? q.toLowerCase() : null;

  let enriched = records.map((item) => {
    const { avgRating, reviewCount } = computeRatingStats(item.reviews);
    const hasActiveJob = item.bookings.some((b) =>
      ACTIVE_JOB_STATUSES.includes(b.status)
    );
    const completedInDb = item.bookings.filter(
      (b) => b.status === BookingStatus.completed
    ).length;
    const jobsCompleted = Math.max(item.jobsCompleted || 0, completedInDb);
    const effectiveAvailable = Boolean(item.isAvailable && !hasActiveJob && item.isVerified);
    const distanceKm = calculateAreaDistanceKm(referenceArea, item.area);
    const etaMinutes = estimateEtaMinutes(distanceKm);

    const { reviews: _reviews, bookings: _bookings, ...profile } = item;
    return {
      ...profile,
      isAvailable: effectiveAvailable,
      hasActiveJob,
      startingPrice: profile.rate,
      avgRating,
      reviewCount,
      completedJobs: jobsCompleted,
      jobsCompleted,
      distanceKm,
      etaMinutes,
    };
  });

  if (availableNow === true) {
    enriched = enriched.filter((w) => w.isAvailable);
  }

  if (typeof maxDistanceKm === 'number') {
    enriched = enriched.filter(
      (w) => w.distanceKm !== null && w.distanceKm <= maxDistanceKm
    );
  }

  if (queryLower) {
    enriched = enriched.filter((w) => {
      return (
        w.user.name.toLowerCase().includes(queryLower) ||
        w.category.toLowerCase().includes(queryLower) ||
        w.area.toLowerCase().includes(queryLower) ||
        w.bio.toLowerCase().includes(queryLower) ||
        w.skills.some((skill) => skill.toLowerCase().includes(queryLower))
      );
    });
  }

  if (typeof minRating === 'number' && minRating > 0) {
    enriched = enriched.filter((w) => w.avgRating >= minRating);
  }

  enriched.sort((a, b) => {
    if (sort === 'distance') {
      const da = a.distanceKm ?? 999;
      const db = b.distanceKm ?? 999;
      return da - db || b.avgRating - a.avgRating;
    }
    if (sort === 'price' || sort === 'rate') {
      return a.rate - b.rate || b.avgRating - a.avgRating;
    }
    if (sort === 'rate_desc') {
      return b.rate - a.rate || b.avgRating - a.avgRating;
    }
    if (sort === 'rating') {
      return (
        b.avgRating - a.avgRating ||
        b.reviewCount - a.reviewCount ||
        Number(b.isAvailable) - Number(a.isAvailable) ||
        Number(b.isVerified) - Number(a.isVerified) ||
        a.rate - b.rate
      );
    }
    return (
      Number(b.isAvailable) - Number(a.isAvailable) ||
      Number(b.isVerified) - Number(a.isVerified) ||
      b.avgRating - a.avgRating ||
      b.reviewCount - a.reviewCount ||
      a.rate - b.rate
    );
  });

  const total = enriched.length;
  const totalPages = Math.max(1, Math.ceil(total / limit));
  const offset = (page - 1) * limit;
  const workers = enriched.slice(offset, offset + limit);

  return {
    workers,
    pagination: {
      page,
      limit,
      total,
      totalPages,
      hasMore: page < totalPages,
    },
  };
}

async function getWorkerById(id, { fromArea } = {}) {
  const profile = await prisma.workerProfile.findUnique({
    where: { id },
    include: {
      user: {
        select: {
          id: true,
          name: true,
          phone: true,
          createdAt: true,
        },
      },
      reviews: {
        where: { isHidden: false },
        orderBy: { createdAt: 'desc' },
        include: {
          customer: {
            select: {
              id: true,
              name: true,
            },
          },
        },
      },
      bookings: {
        where: {
          status: { in: [...ACTIVE_JOB_STATUSES, BookingStatus.completed] },
        },
        select: { id: true, status: true },
      },
    },
  });

  if (!profile) {
    throw new AppError('Worker profile not found.', 404);
  }

  const { avgRating, reviewCount } = computeRatingStats(profile.reviews);
  const hasActiveJob = profile.bookings.some((b) =>
    ACTIVE_JOB_STATUSES.includes(b.status)
  );
  const completedInDb = profile.bookings.filter(
    (b) => b.status === BookingStatus.completed
  ).length;
  const jobsCompleted = Math.max(profile.jobsCompleted || 0, completedInDb);
  const distanceKm = calculateAreaDistanceKm(fromArea || 'G-10', profile.area);
  const { bookings: _bookings, ...rest } = profile;

  return {
    ...rest,
    isAvailable: Boolean(profile.isAvailable && !hasActiveJob && profile.isVerified && !profile.isSuspended),
    hasActiveJob,
    startingPrice: profile.rate,
    avgRating,
    reviewCount,
    completedJobs: jobsCompleted,
    jobsCompleted,
    distanceKm,
    etaMinutes: estimateEtaMinutes(distanceKm),
  };
}

async function getMyProfile(userId) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    include: {
      user: {
        select: {
          id: true,
          name: true,
          email: true,
          phone: true,
          role: true,
          languagePref: true,
          createdAt: true,
        },
      },
      reviews: {
        where: { isHidden: false },
        select: { rating: true, isHidden: true },
      },
      bookings: {
        where: { status: { in: ACTIVE_JOB_STATUSES } },
        select: { id: true, status: true },
      },
      verificationRequests: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        select: {
          id: true,
          status: true,
          adminRemark: true,
          documentUrl: true,
          createdAt: true,
        },
      },
    },
  });

  if (!profile) return null;

  const { avgRating, reviewCount } = computeRatingStats(profile.reviews);
  const activeBooking = profile.bookings[0] || null;
  const { reviews: _reviews, bookings: _bookings, verificationRequests, ...rest } = profile;

  return {
    ...rest,
    hasActiveJob: Boolean(activeBooking),
    activeBookingId: activeBooking?.id || null,
    reviewCount,
    ratingAverage: avgRating,
    avgRating,
    latestVerification: verificationRequests[0] || null,
  };
}

async function upsertMyProfile(userId, payload) {
  const {
    fullName,
    phone,
    category,
    skills,
    rate,
    city,
    area,
    workingHours,
    bio,
    experienceYears,
    profilePhotoUrl,
    workPhotoUrls,
    languagePref,
  } = payload;

  const optionalUpdate = {
    ...(city !== undefined ? { city } : {}),
    ...(workingHours !== undefined ? { workingHours } : {}),
    ...(experienceYears !== undefined ? { experienceYears } : {}),
    ...(profilePhotoUrl !== undefined ? { profilePhotoUrl } : {}),
    ...(workPhotoUrls !== undefined ? { workPhotoUrls } : {}),
    ...(languagePref !== undefined ? { languagePref } : {}),
  };

  const userUpdateData = {
    ...(fullName ? { name: fullName } : {}),
    ...(phone ? { phone } : {}),
    ...(languagePref ? { languagePref } : {}),
  };

  let profile;
  try {
    profile = await prisma.$transaction(async (tx) => {
      if (Object.keys(userUpdateData).length > 0) {
        await tx.user.update({
          where: { id: userId },
          data: userUpdateData,
        });
      }

      return tx.workerProfile.upsert({
        where: { userId },
        create: {
          userId,
          category,
          skills,
          rate,
          city: city || 'Islamabad',
          area,
          workingHours: workingHours || '',
          bio: bio || '',
          isVerified: false,
          isAvailable: false,
          ...optionalUpdate,
        },
        update: {
          category,
          skills,
          rate,
          area,
          bio: bio || '',
          ...optionalUpdate,
        },
        include: {
          user: {
            select: {
              id: true,
              name: true,
              email: true,
              phone: true,
              role: true,
              createdAt: true,
            },
          },
        },
      });
    });
  } catch (err) {
    if (err && err.code === 'P2002') {
      throw new AppError(
        'This mobile number is already registered with another account.',
        409
      );
    }
    throw err;
  }

  return profile;
}

async function getMyAvailability(userId) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      id: true,
      isAvailable: true,
      isVerified: true,
      isSuspended: true,
      bookings: {
        where: { status: { in: ACTIVE_JOB_STATUSES } },
        select: { id: true, status: true },
        take: 1,
      },
    },
  });

  if (!profile) {
    throw new AppError('Please complete your worker profile first.', 404);
  }

  const activeJob = profile.bookings[0] || null;
  return {
    isAvailable: Boolean(profile.isAvailable && !activeJob && profile.isVerified && !profile.isSuspended),
    isVerified: profile.isVerified,
    isSuspended: profile.isSuspended,
    hasActiveJob: Boolean(activeJob),
    activeBookingId: activeJob?.id || null,
  };
}

async function setMyAvailability(userId, isAvailable) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      id: true,
      isVerified: true,
      isSuspended: true,
      bookings: {
        where: { status: { in: ACTIVE_JOB_STATUSES } },
        select: { id: true },
        take: 1,
      },
    },
  });

  if (!profile) {
    throw new AppError('Please complete your worker profile first.', 404);
  }

  if (isAvailable) {
    if (profile.isSuspended) {
      throw new AppError('Your account is suspended and cannot go available.', 403);
    }
    if (!profile.isVerified) {
      throw new AppError(
        'Only verified workers can switch to Available. Please complete admin verification first.',
        400
      );
    }
    if (profile.bookings.length > 0) {
      throw new AppError(
        'You have an active job in progress. Finish it before going Available again.',
        409,
        undefined,
        { code: 'ACTIVE_JOB_EXISTS' }
      );
    }
  }

  await prisma.workerProfile.update({
    where: { id: profile.id },
    data: { isAvailable },
  });

  return getMyAvailability(userId);
}

async function updateMyPhotos(userId, { profilePhotoUrl, workPhotoUrls }) {
  const existing = await prisma.workerProfile.findUnique({
    where: { userId },
  });
  if (!existing) {
    throw new AppError('Please save your worker profile before uploading photos.', 404);
  }

  const data = {};
  if (profilePhotoUrl) {
    data.profilePhotoUrl = profilePhotoUrl;
  }
  if (Array.isArray(workPhotoUrls) && workPhotoUrls.length > 0) {
    const merged = [...(existing.workPhotoUrls || []), ...workPhotoUrls];
    data.workPhotoUrls = merged.slice(-6);
  }

  if (Object.keys(data).length === 0) {
    throw new AppError('Please attach a profile photo or at least one work photo.', 400);
  }

  return prisma.workerProfile.update({
    where: { id: existing.id },
    data,
  });
}

module.exports = {
  listWorkers,
  getWorkerById,
  getMyProfile,
  upsertMyProfile,
  getMyAvailability,
  setMyAvailability,
  updateMyPhotos,
};
