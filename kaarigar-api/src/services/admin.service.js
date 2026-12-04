const { Role, VerificationStatus, ComplaintStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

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
    carpenter: 0,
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

async function listWorkers({ status } = {}) {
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
      reviews: { select: { rating: true } },
      verificationRequests: {
        orderBy: { createdAt: 'desc' },
        take: 1,
      },
    },
    orderBy: [{ isVerified: 'asc' }, { user: { createdAt: 'desc' } }],
  });

  const enriched = workers.map((w) => {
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
      verificationStatus,
      latestVerificationId: latest?.id || null,
      avgRating,
      reviewCount,
      createdAt: w.user.createdAt,
    };
  });

  if (status && status !== 'all') {
    return enriched.filter((w) => w.verificationStatus === status.toLowerCase());
  }
  return enriched;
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

    // Reflect updated isVerified on returned worker object cleanly.
    updatedVerification.worker.isVerified = status === VerificationStatus.approved;
    return updatedVerification;
  });
}

module.exports = {
  getPlatformStats,
  listWorkers,
  listVerifications,
  getVerificationById,
  reviewVerification,
};
