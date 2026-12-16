const express = require('express');
const { Role } = require('@prisma/client');
const verificationController = require('../controllers/verification.controller');
const { authenticate, authorize } = require('../middleware/auth');
const { agentRateLimiter } = require('../middleware/rateLimiter');
const { verificationUpload, cnicScanUpload } = require('../middleware/upload');

const router = express.Router();

// Private CNIC document viewer: accessible ONLY to the owning worker or an admin
router.get(
  '/documents/:filename',
  authenticate,
  authorize(Role.worker, Role.admin),
  verificationController.getPrivateDocument
);

// All remaining verification submission & OCR routes are strictly Worker-only
router.use(authenticate, authorize(Role.worker));

router.post(
  '/scan-cnic',
  agentRateLimiter,
  cnicScanUpload.fields([
    { name: 'frontImage', maxCount: 1 },
    { name: 'backImage', maxCount: 1 },
    { name: 'document', maxCount: 1 },
  ]),
  verificationController.scanCnicDocuments
);

router.post(
  '/',
  verificationUpload.fields([
    { name: 'document', maxCount: 1 },
    { name: 'frontImage', maxCount: 1 },
    { name: 'backImage', maxCount: 1 },
  ]),
  verificationController.submitVerification
);

router.get('/me', verificationController.getMyVerification);

module.exports = router;
