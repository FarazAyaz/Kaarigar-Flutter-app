const express = require('express');
const { Role } = require('@prisma/client');
const reviewController = require('../controllers/review.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const { voiceUpload } = require('../middleware/upload');
const { createReviewSchema } = require('../validators/review.validator');

const router = express.Router();

router.post(
  '/',
  authenticate,
  authorize(Role.customer),
  voiceUpload.single('voice'),
  validate(createReviewSchema),
  reviewController.createReview
);

router.get(
  '/worker/me',
  authenticate,
  authorize(Role.worker),
  reviewController.getMyWorkerReviews
);

module.exports = router;
