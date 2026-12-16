const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const multer = require('multer');
const AppError = require('../utils/AppError');

const UPLOADS_ROOT =
  process.env.UPLOADS_DIR && process.env.UPLOADS_DIR.trim()
    ? path.resolve(process.env.UPLOADS_DIR.trim())
    : path.resolve(__dirname, '../../uploads');
// Private directory OUTSIDE public `/uploads` static serving for sensitive CNIC documents
const PRIVATE_UPLOADS_ROOT =
  process.env.PRIVATE_UPLOADS_DIR && process.env.PRIVATE_UPLOADS_DIR.trim()
    ? path.resolve(process.env.PRIVATE_UPLOADS_DIR.trim())
    : path.resolve(__dirname, '../../private_uploads');
const PRIVATE_VERIFICATIONS_DIR = path.join(PRIVATE_UPLOADS_ROOT, 'verifications');
const PRIVATE_CNIC_TMP_DIR = path.join(PRIVATE_UPLOADS_ROOT, 'cnic_tmp');
const VERIFICATIONS_DIR = path.join(UPLOADS_ROOT, 'verifications');
const VOICE_DIR = path.join(UPLOADS_ROOT, 'voice');
const PHOTOS_DIR = path.join(UPLOADS_ROOT, 'photos');
const COMPLETIONS_DIR = path.join(UPLOADS_ROOT, 'completions');
const WORKERS_DIR = path.join(UPLOADS_ROOT, 'workers');

for (const dir of [
  PRIVATE_VERIFICATIONS_DIR,
  PRIVATE_CNIC_TMP_DIR,
  VERIFICATIONS_DIR,
  VOICE_DIR,
  PHOTOS_DIR,
  COMPLETIONS_DIR,
  WORKERS_DIR,
]) {
  fs.mkdirSync(dir, { recursive: true });
}

const UPLOAD_MAX_MB = Number.parseInt(process.env.UPLOAD_MAX_MB || '5', 10) || 5;
const PHOTO_MAX_BYTES = UPLOAD_MAX_MB * 1024 * 1024;
const VOICE_MAX_BYTES = 2 * 1024 * 1024; // 2 MB strict cap for voice notes

const ALLOWED_DOC_MIMES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'application/pdf',
]);

const ALLOWED_IMAGE_MIMES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
]);

const ALLOWED_AUDIO_MIMES = new Set([
  'audio/mpeg',
  'audio/mp3',
  'audio/mp4',
  'audio/x-m4a',
  'audio/m4a',
  'audio/aac',
  'audio/wav',
  'audio/x-wav',
  'audio/wave',
  'audio/ogg',
  'audio/webm',
  'audio/3gpp',
  'application/octet-stream', // fallback when mobile sends raw m4a/wav with audio extension
]);

const ALLOWED_AUDIO_EXTS = new Set([
  '.m4a',
  '.mp3',
  '.aac',
  '.wav',
  '.ogg',
  '.webm',
  '.3gp',
  '.mp4',
]);

function makeSafeFilename(prefix, originalname, fallbackExt) {
  const ext = path.extname(originalname || '').toLowerCase() || fallbackExt;
  const safeExt = /^\.[a-z0-9]{1,5}$/.test(ext) ? ext : fallbackExt;
  return `${prefix}-${Date.now()}-${crypto.randomUUID().slice(0, 8)}${safeExt}`;
}

function makeDiskStorage(dir, prefix, fallbackExt) {
  return multer.diskStorage({
    destination: (_req, _file, cb) => cb(null, dir),
    filename: (_req, file, cb) =>
      cb(null, makeSafeFilename(prefix, file.originalname, fallbackExt)),
  });
}

function isAllowedAudioFile(file) {
  const mime = (file.mimetype || '').toLowerCase();
  const ext = path.extname(file.originalname || '').toLowerCase();
  if (mime === 'application/octet-stream') {
    return ALLOWED_AUDIO_EXTS.has(ext);
  }
  return ALLOWED_AUDIO_MIMES.has(mime);
}

const verificationUpload = multer({
  storage: makeDiskStorage(PRIVATE_VERIFICATIONS_DIR, 'cnic', '.jpg'),
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_IMAGE_MIMES.has((file.mimetype || '').toLowerCase())) {
      return cb(
        new AppError(
          'Unsupported CNIC image format. Please upload a JPG, PNG, or WebP image (max 5 MB).',
          400
        )
      );
    }
    return cb(null, true);
  },
  limits: { fileSize: PHOTO_MAX_BYTES },
});

const cnicScanUpload = multer({
  storage: makeDiskStorage(PRIVATE_CNIC_TMP_DIR, 'scan', '.jpg'),
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_IMAGE_MIMES.has((file.mimetype || '').toLowerCase())) {
      return cb(
        new AppError(
          'Unsupported CNIC image format. Please upload a JPG, PNG, or WebP image (max 5 MB).',
          400
        )
      );
    }
    return cb(null, true);
  },
  limits: { fileSize: PHOTO_MAX_BYTES },
});

const voiceUpload = multer({
  storage: makeDiskStorage(VOICE_DIR, 'voice', '.m4a'),
  fileFilter: (_req, file, cb) => {
    if (!isAllowedAudioFile(file)) {
      return cb(
        new AppError(
          'Unsupported audio format. Please record or upload M4A, MP3, WAV, OGG, or WebM audio.',
          400
        )
      );
    }
    return cb(null, true);
  },
  limits: { fileSize: VOICE_MAX_BYTES },
});

const photoUpload = multer({
  storage: makeDiskStorage(PHOTOS_DIR, 'photo', '.jpg'),
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_IMAGE_MIMES.has((file.mimetype || '').toLowerCase())) {
      return cb(
        new AppError(
          'Unsupported image format. Please upload JPG, PNG, or WebP.',
          400
        )
      );
    }
    return cb(null, true);
  },
  limits: { fileSize: PHOTO_MAX_BYTES },
});

const completionUpload = multer({
  storage: makeDiskStorage(COMPLETIONS_DIR, 'done', '.jpg'),
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_IMAGE_MIMES.has((file.mimetype || '').toLowerCase())) {
      return cb(
        new AppError(
          'Unsupported completion photo format. Please upload JPG, PNG, or WebP.',
          400
        )
      );
    }
    return cb(null, true);
  },
  limits: { fileSize: PHOTO_MAX_BYTES },
});

const workerPhotoUpload = multer({
  storage: makeDiskStorage(WORKERS_DIR, 'worker', '.jpg'),
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_IMAGE_MIMES.has((file.mimetype || '').toLowerCase())) {
      return cb(
        new AppError(
          'Unsupported worker photo format. Please upload JPG, PNG, or WebP.',
          400
        )
      );
    }
    return cb(null, true);
  },
  limits: { fileSize: PHOTO_MAX_BYTES },
});

const diagnosisUpload = multer({
  storage: multer.diskStorage({
    destination: (_req, file, cb) => {
      if (file.fieldname === 'audio') return cb(null, VOICE_DIR);
      return cb(null, PHOTOS_DIR);
    },
    filename: (_req, file, cb) => {
      if (file.fieldname === 'audio') {
        return cb(null, makeSafeFilename('diag-voice', file.originalname, '.m4a'));
      }
      return cb(null, makeSafeFilename('diag-photo', file.originalname, '.jpg'));
    },
  }),
  fileFilter: (_req, file, cb) => {
    if (file.fieldname === 'audio') {
      if (!isAllowedAudioFile(file)) {
        return cb(new AppError('Unsupported audio format for voice diagnosis.', 400));
      }
      return cb(null, true);
    }
    if (!ALLOWED_IMAGE_MIMES.has((file.mimetype || '').toLowerCase())) {
      return cb(new AppError('Unsupported photo format. Use JPG, PNG, or WebP.', 400));
    }
    return cb(null, true);
  },
  limits: { fileSize: PHOTO_MAX_BYTES },
});

module.exports = {
  verificationUpload,
  cnicScanUpload,
  voiceUpload,
  photoUpload,
  completionUpload,
  workerPhotoUpload,
  diagnosisUpload,
  UPLOADS_ROOT,
  PRIVATE_UPLOADS_ROOT,
  PRIVATE_VERIFICATIONS_DIR,
  PRIVATE_CNIC_TMP_DIR,
  VERIFICATIONS_DIR,
  VOICE_DIR,
  PHOTOS_DIR,
  COMPLETIONS_DIR,
  WORKERS_DIR,
};
