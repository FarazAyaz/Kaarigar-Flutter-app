const express = require('express');
const { Role } = require('@prisma/client');
const verificationController = require('../controllers/verification.controller');
const { authenticate, authorize } = require('../middleware/auth');
const { verificationUpload } = require('../middleware/upload');

const router = express.Router();

router.use(authenticate, authorize(Role.worker));

router.post(
  '/',
  verificationUpload.single('document'),
  verificationController.submitVerification
);

router.get('/me', verificationController.getMyVerification);

module.exports = router;
