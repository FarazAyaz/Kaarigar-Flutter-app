const { VerificationStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

async function submitVerificationRequest(
  userId,
  { identityDetails, extractedText, skillDetails, documentUrl }
) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      id: true,
      isVerified: true,
    },
  });

  if (!profile) {
    throw new AppError(
      'Please complete your worker profile before applying for verification.',
      400
    );
  }

  if (profile.isVerified) {
    throw new AppError('Your worker profile is already verified.', 409);
  }

  const existingPending = await prisma.verificationRequest.findFirst({
    where: {
      workerId: profile.id,
      status: VerificationStatus.pending,
    },
    select: { id: true },
  });

  if (existingPending) {
    throw new AppError(
      'You already have a pending verification request under review.',
      409
    );
  }

  const request = await prisma.verificationRequest.create({
    data: {
      workerId: profile.id,
      identityDetails,
      extractedText: extractedText || null,
      skillDetails,
      documentUrl: documentUrl || null,
      status: VerificationStatus.pending,
    },
  });

  return request;
}

async function getMyVerificationStatus(userId) {
  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      id: true,
      isVerified: true,
      verificationRequests: {
        orderBy: { createdAt: 'desc' },
      },
    },
  });

  if (!profile) {
    return {
      hasProfile: false,
      status: 'not_submitted',
      isVerified: false,
      adminRemark: null,
      latestRequest: null,
      history: [],
    };
  }

  const latestRequest = profile.verificationRequests[0] || null;
  const status = profile.isVerified
    ? VerificationStatus.approved
    : latestRequest
      ? latestRequest.status
      : 'not_submitted';

  return {
    hasProfile: true,
    status,
    isVerified: profile.isVerified,
    adminRemark: latestRequest?.adminRemark || null,
    latestRequest,
    history: profile.verificationRequests,
  };
}

module.exports = {
  submitVerificationRequest,
  getMyVerificationStatus,
};
