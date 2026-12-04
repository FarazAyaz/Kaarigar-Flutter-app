const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const multer = require('multer');
const AppError = require('../utils/AppError');

const VERIFICATIONS_DIR = path.resolve(__dirname, '../../uploads/verifications');
fs.mkdirSync(VERIFICATIONS_DIR, { recursive: true });

const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'application/pdf',
]);

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    cb(null, VERIFICATIONS_DIR);
  },
  filename: (_req, file, cb) => {
    const ext = path.extname(file.originalname || '').toLowerCase() || '.jpg';
    const safeExt = /^\.[a-z0-9]{1,5}$/.test(ext) ? ext : '.jpg';
    cb(null, `id-${Date.now()}-${crypto.randomUUID().slice(0, 8)}${safeExt}`);
  },
});

function fileFilter(_req, file, cb) {
  if (!ALLOWED_MIME_TYPES.has(file.mimetype)) {
    return cb(
      new AppError(
        'Unsupported document format. Please upload a JPG, PNG, WebP, or PDF file.',
        400
      )
    );
  }
  return cb(null, true);
}

const verificationUpload = multer({
  storage,
  fileFilter,
  limits: {
    fileSize: 5 * 1024 * 1024, // 5 MB
  },
});

module.exports = {
  verificationUpload,
  VERIFICATIONS_DIR,
};
