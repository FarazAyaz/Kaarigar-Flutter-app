const express = require('express');
const { Role } = require('@prisma/client');
const workerController = require('../controllers/worker.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const {
  upsertWorkerProfileSchema,
  listWorkersQuerySchema,
} = require('../validators/worker.validator');

const router = express.Router();

// Worker self-profile routes MUST come before /:id.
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

// Public / customer discovery routes
router.get(
  '/',
  validate(listWorkersQuerySchema, 'query'),
  workerController.listWorkers
);

router.get('/:id', workerController.getWorkerById);

module.exports = router;
