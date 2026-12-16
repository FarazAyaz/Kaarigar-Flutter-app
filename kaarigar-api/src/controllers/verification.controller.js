const fs = require('node:fs/promises');
const verificationService = require('../services/verification.service');
const cnicOcrService = require('../services/cnicOcr.service');
const { createVerificationSchema } = require('../validators/verification.validator');
const AppError = require('../utils/AppError');
const { sendSuccess } = require('../utils/response');

async function cleanupUploadedFiles(files = []) {
  for (const file of files) {
    if (!file?.path) continue;
    try {
      await fs.unlink(file.path);
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}

/**
 * POST /verification/scan-cnic (Worker only)
 * Runs Node.js Tesseract.js OCR on uploaded CNIC front (required) + back (optional)
 * images and deletes temporary scan files immediately after OCR.
 */
async function scanCnicDocuments(req, res) {
  const filesMap = req.files || {};
  const frontFile =
    (Array.isArray(filesMap.frontImage) ? filesMap.frontImage[0] : null) ||
    (Array.isArray(filesMap.document) ? filesMap.document[0] : null) ||
    req.file ||
    null;
  const backFile = Array.isArray(filesMap.backImage)
    ? filesMap.backImage[0]
    : null;

  if (!frontFile) {
    await cleanupUploadedFiles([backFile]);
    throw new AppError(
      'Please upload the CNIC front-side image (JPG, PNG, or WebP, max 5 MB).',
      400
    );
  }

  try {
    const result = await cnicOcrService.scanCnicImages({
      frontFilePath: frontFile.path,
      backFilePath: backFile?.path || null,
    });
    return sendSuccess(res, result, 200);
  } finally {
    // Always remove temporary OCR images immediately after scanning
    await cleanupUploadedFiles([frontFile, backFile]);
  }
}

/**
 * POST /verification (Worker only)
 * Saves CNIC front (and optional back) image in private storage and creates a
 * `pending` verification request for manual Admin review.
 */
async function submitVerification(req, res) {
  const filesMap = req.files || {};
  const frontFile =
    (Array.isArray(filesMap.frontImage) ? filesMap.frontImage[0] : null) ||
    (Array.isArray(filesMap.document) ? filesMap.document[0] : null) ||
    req.file ||
    null;
  const backFile = Array.isArray(filesMap.backImage)
    ? filesMap.backImage[0]
    : null;
  const allFiles = [frontFile, backFile].filter(Boolean);

  const parsed = createVerificationSchema.safeParse(req.body);
  if (!parsed.success) {
    await cleanupUploadedFiles(allFiles);
    const errors = parsed.error.issues.map((issue) => ({
      field: issue.path.length > 0 ? issue.path.join('.') : 'body',
      message: issue.message,
    }));
    throw new AppError('Validation failed', 400, errors);
  }

  // Private URL served ONLY via authenticated GET /verification/documents/:filename
  const uploadedFrontUrl = frontFile
    ? `/verification/documents/${frontFile.filename}`
    : parsed.data.documentUrl || null;
  const uploadedBackUrl = backFile
    ? `/verification/documents/${backFile.filename}`
    : parsed.data.backDocumentUrl || null;

  try {
    const verification = await verificationService.submitVerificationRequest(
      req.user.id,
      {
        identityDetails: parsed.data.identityDetails,
        extractedText: parsed.data.extractedText || null,
        extractedFields: parsed.data.extractedFields || null,
        skillDetails: parsed.data.skillDetails,
        documentUrl: uploadedFrontUrl,
        backDocumentUrl: uploadedBackUrl,
      }
    );

    return sendSuccess(res, { verification }, 201);
  } catch (error) {
    await cleanupUploadedFiles(allFiles);
    throw error;
  }
}

async function getMyVerification(req, res) {
  const result = await verificationService.getMyVerificationStatus(req.user.id);
  return sendSuccess(res, result, 200);
}

/**
 * GET /verification/documents/:filename (Owning Worker or Admin ONLY)
 */
async function getPrivateDocument(req, res) {
  const filePath = await verificationService.resolveAuthorizedDocumentPath(
    req.params.filename,
    req.user
  );
  res.setHeader('Cache-Control', 'private, no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  return res.sendFile(filePath);
}

module.exports = {
  scanCnicDocuments,
  submitVerification,
  getMyVerification,
  getPrivateDocument,
};
