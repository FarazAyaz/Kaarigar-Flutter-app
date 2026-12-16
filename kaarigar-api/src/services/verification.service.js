const fs = require('node:fs');
const path = require('node:path');
const { Role, VerificationStatus } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');
const {
  PRIVATE_VERIFICATIONS_DIR,
  VERIFICATIONS_DIR,
} = require('../middleware/upload');

async function submitVerificationRequest(
  userId,
  {
    identityDetails,
    extractedText,
    extractedFields,
    skillDetails,
    documentUrl,
    backDocumentUrl,
  }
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

  // Always create as `pending` — OCR never auto-approves or verifies a worker
  const request = await prisma.verificationRequest.create({
    data: {
      workerId: profile.id,
      identityDetails,
      extractedText: extractedText || null,
      extractedFields: extractedFields || undefined,
      skillDetails,
      documentUrl: documentUrl || null,
      backDocumentUrl: backDocumentUrl || null,
      status: VerificationStatus.pending,
    },
  });

  return request;
}

/**
 * Resolves a private CNIC document file path ONLY if the caller is an Admin
 * or the Worker who owns that verification request.
 */
async function resolveAuthorizedDocumentPath(filename, user) {
  const safeName = path.basename(String(filename || ''));
  if (!safeName || safeName !== filename || !/^[a-zA-Z0-9._-]+$/.test(safeName)) {
    throw new AppError('Invalid document filename.', 400);
  }

  const protectedUrl = `/verification/documents/${safeName}`;
  const legacyUrl = `/uploads/verifications/${safeName}`;

  const record = await prisma.verificationRequest.findFirst({
    where: {
      OR: [
        { documentUrl: protectedUrl },
        { backDocumentUrl: protectedUrl },
        { documentUrl: legacyUrl },
        { backDocumentUrl: legacyUrl },
      ],
    },
    include: {
      worker: { select: { userId: true } },
    },
  });

  if (!record) {
    throw new AppError('Document not found.', 404);
  }

  const isAdmin = user?.role === Role.admin;
  const isOwnerWorker =
    user?.role === Role.worker && record.worker?.userId === user.id;

  if (!isAdmin && !isOwnerWorker) {
    throw new AppError(
      'Access denied. Only the owning worker or an admin can view CNIC documents.',
      403
    );
  }

  const privatePath = path.join(PRIVATE_VERIFICATIONS_DIR, safeName);
  if (fs.existsSync(privatePath)) return privatePath;

  const legacyPath = path.join(VERIFICATIONS_DIR, safeName);
  if (fs.existsSync(legacyPath)) return legacyPath;

  throw new AppError('Document file is unavailable on disk.', 404);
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
  resolveAuthorizedDocumentPath,
};
