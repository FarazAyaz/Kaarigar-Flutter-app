const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

function computeRatingStats(reviews) {
  const reviewCount = reviews.length;
  const avgRating =
    reviewCount > 0
      ? Number(
          (
            reviews.reduce((sum, r) => sum + r.rating, 0) / reviewCount
          ).toFixed(1)
        )
      : 0;
  return { avgRating, reviewCount };
}

async function listWorkers(filters = {}) {
  const {
    category,
    area,
    q,
    verified,
    minRating,
    maxRate,
    sort,
    page = 1,
    limit = 10,
  } = filters;

  const where = {};
  if (category) where.category = category;
  if (typeof verified === 'boolean') where.isVerified = verified;
  if (area) {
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
        select: { rating: true },
      },
      bookings: {
        where: { status: 'completed' },
        select: { id: true },
      },
    },
  });

  const queryLower = q ? q.toLowerCase() : null;

  let enriched = records.map((item) => {
    const { avgRating, reviewCount } = computeRatingStats(item.reviews);
    const completedJobs = item.bookings.length;
    const { reviews: _reviews, bookings: _bookings, ...profile } = item;
    return {
      ...profile,
      avgRating,
      reviewCount,
      completedJobs,
    };
  });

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
    if (sort === 'rate') {
      return a.rate - b.rate || b.avgRating - a.avgRating;
    }
    if (sort === 'rate_desc') {
      return b.rate - a.rate || b.avgRating - a.avgRating;
    }
    if (sort === 'rating') {
      return (
        b.avgRating - a.avgRating ||
        b.reviewCount - a.reviewCount ||
        Number(b.isVerified) - Number(a.isVerified) ||
        a.rate - b.rate
      );
    }
    // Default marketplace ordering: verified first, then top-rated, then review count.
    return (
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

async function getWorkerById(id) {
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
        where: { status: 'completed' },
        select: { id: true },
      },
    },
  });

  if (!profile) {
    throw new AppError('Worker profile not found.', 404);
  }

  const { avgRating, reviewCount } = computeRatingStats(profile.reviews);
  const completedJobs = profile.bookings.length;
  const { bookings: _bookings, ...rest } = profile;
  return {
    ...rest,
    avgRating,
    reviewCount,
    completedJobs,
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
          createdAt: true,
        },
      },
      reviews: {
        select: { rating: true },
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

  if (!profile) {
    return null;
  }

  const { avgRating, reviewCount } = computeRatingStats(profile.reviews);

  const { reviews: _reviews, verificationRequests, ...rest } = profile;
  return {
    ...rest,
    reviewCount,
    ratingAverage: avgRating,
    avgRating,
    latestVerification: verificationRequests[0] || null,
  };
}

async function upsertMyProfile(userId, payload) {
  const { category, skills, rate, area, bio } = payload;

  // isVerified is strictly controlled by admin approval.
  const profile = await prisma.workerProfile.upsert({
    where: { userId },
    create: {
      userId,
      category,
      skills,
      rate,
      area,
      bio: bio || '',
      isVerified: false,
    },
    update: {
      category,
      skills,
      rate,
      area,
      bio: bio || '',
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

  return profile;
}

module.exports = {
  listWorkers,
  getWorkerById,
  getMyProfile,
  upsertMyProfile,
};
