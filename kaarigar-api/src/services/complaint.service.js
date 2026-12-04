const { ComplaintStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

const COMPLAINT_INCLUDE = {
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
};

async function createComplaint(customerId, { workerId, description }) {
  const worker = await prisma.workerProfile.findUnique({
    where: { id: workerId },
    select: { id: true, userId: true },
  });

  if (!worker) {
    throw new AppError('Worker profile not found.', 404);
  }

  if (worker.userId === customerId) {
    throw new AppError('You cannot file a complaint against yourself.', 400);
  }

  const complaint = await prisma.complaint.create({
    data: {
      customerId,
      workerId,
      description,
      status: ComplaintStatus.open,
    },
    include: COMPLAINT_INCLUDE,
  });

  return complaint;
}

async function listCustomerComplaints(customerId) {
  return prisma.complaint.findMany({
    where: { customerId },
    include: COMPLAINT_INCLUDE,
    orderBy: { createdAt: 'desc' },
  });
}

async function listAdminComplaints({ status } = {}) {
  const where = {};
  if (status && status !== 'all') {
    where.status = status;
  }

  return prisma.complaint.findMany({
    where,
    include: COMPLAINT_INCLUDE,
    orderBy: { createdAt: 'desc' },
  });
}

async function resolveComplaint(id, { status, adminRemark }) {
  const existing = await prisma.complaint.findUnique({
    where: { id },
    select: { id: true, status: true },
  });

  if (!existing) {
    throw new AppError('Complaint not found.', 404);
  }

  if (
    existing.status === ComplaintStatus.resolved ||
    existing.status === ComplaintStatus.dismissed
  ) {
    throw new AppError(
      `This complaint has already been ${existing.status}.`,
      409
    );
  }

  return prisma.complaint.update({
    where: { id },
    data: {
      status,
      adminRemark,
    },
    include: COMPLAINT_INCLUDE,
  });
}

module.exports = {
  createComplaint,
  listCustomerComplaints,
  listAdminComplaints,
  resolveComplaint,
};
