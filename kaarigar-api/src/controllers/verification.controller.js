const fs = require('node:fs/promises');
const verificationService = require('../services/verification.service');
const { createVerificationSchema } = require('../validators/verification.validator');
const AppError = require('../utils/AppError');
const { sendSuccess } = require('../utils/response');

async function cleanupUploadedFile(file) {
  if (!file?.path) return;
  try {
    await fs.unlink(file.path);
  } catch (_) {
    // Ignore cleanup errors.
  }
}

async function submitVerification(req, res) {
  const parsed = createVerificationSchema.safeParse(req.body);
  if (!parsed.success) {
    await cleanupUploadedFile(req.file);
    const errors = parsed.error.issues.map((issue) => ({
      field: issue.path.length > 0 ? issue.path.join('.') : 'body',
      message: issue.message,
    }));
    throw new AppError('Validation failed', 400, errors);
  }

  const uploadedUrl = req.file
    ? `/uploads/verifications/${req.file.filename}`
    : parsed.data.documentUrl || null;

  try {
    const verification = await verificationService.submitVerificationRequest(
      req.user.id,
      {
        identityDetails: parsed.data.identityDetails,
        extractedText: parsed.data.extractedText || null,
        skillDetails: parsed.data.skillDetails,
        documentUrl: uploadedUrl,
      }
    );

    return sendSuccess(res, { verification }, 201);
  } catch (error) {
    await cleanupUploadedFile(req.file);
    throw error;
  }
}

async function getMyVerification(req, res) {
  const result = await verificationService.getMyVerificationStatus(req.user.id);
  return sendSuccess(res, result, 200);
}

module.exports = {
  submitVerification,
  getMyVerification,
};
