const express = require('express');
const { Role } = require('@prisma/client');
const workerController = require('../controllers/worker.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const { workerPhotoUpload } = require('../middleware/upload');
const {
  upsertWorkerProfileSchema,
  updateAvailabilitySchema,
  listWorkersQuerySchema,
} = require('../validators/worker.validator');

const router = express.Router();

// Worker self-profile & availability routes MUST come before /:id.
router.get(
  '/me/profile',
  authenticate,
  authorize(Role.worker),
  workerController.getMyProfile
);

router.put(
  '/me/profile',
  authenticate,
  authorize(Role.worker),
  validate(upsertWorkerProfileSchema),
  workerController.upsertMyProfile
);

router.post(
  '/me/photos',
  authenticate,
  authorize(Role.worker),
  workerPhotoUpload.fields([
    { name: 'profilePhoto', maxCount: 1 },
    { name: 'workPhotos', maxCount: 4 },
  ]),
  workerController.uploadMyPhotos
);

router.get(
  '/me/availability',
  authenticate,
  authorize(Role.worker),
  workerController.getMyAvailability
);

router.patch(
  '/me/availability',
  authenticate,
  authorize(Role.worker),
  validate(updateAvailabilitySchema),
  workerController.updateMyAvailability
);

// Public / customer discovery routes
router.get(
  '/',
  validate(listWorkersQuerySchema, 'query'),
  workerController.listWorkers
);

router.get('/:id/review-summary', workerController.getWorkerReviewSummary);

router.get('/:id', workerController.getWorkerById);

module.exports = router;
