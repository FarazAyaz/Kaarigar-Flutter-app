const express = require('express');
const { Role } = require('@prisma/client');
const adminController = require('../controllers/admin.controller');
const complaintController = require('../controllers/complaint.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const {
  listVerificationsQuerySchema,
  reviewVerificationSchema,
  resolveFlagSchema,
} = require('../validators/admin.validator');
const {
  listComplaintsQuerySchema,
  resolveComplaintSchema,
} = require('../validators/complaint.validator');

const router = express.Router();

// Strictly admin-only (returns 401 if unauthenticated, 403 for customer/worker).
router.use(authenticate, authorize(Role.admin));

router.get('/stats', adminController.getStats);
router.get('/overview', adminController.getOverview);
router.get('/trust', adminController.getTrust);

router.get('/workers', adminController.listWorkers);
router.patch('/workers/:id/suspend', adminController.suspendWorker);
router.patch('/workers/:id/unsuspend', adminController.unsuspendWorker);

router.get('/bookings', adminController.listBookings);

router.get('/flags', adminController.listFlags);
router.patch(
  '/flags/:id',
  validate(resolveFlagSchema),
  adminController.resolveFlag
);

router.get(
  '/verifications',
  validate(listVerificationsQuerySchema, 'query'),
  adminController.listVerifications
);

router.get('/verifications/:id', adminController.getVerificationById);

router.patch(
  '/verifications/:id',
  validate(reviewVerificationSchema),
  adminController.reviewVerification
);

router.get(
  '/complaints',
  validate(listComplaintsQuerySchema, 'query'),
  complaintController.listAdminComplaints
);

router.patch(
  '/complaints/:id',
  validate(resolveComplaintSchema),
  complaintController.resolveComplaint
);

module.exports = router;
