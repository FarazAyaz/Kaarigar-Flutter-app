const express = require('express');
const { Role } = require('@prisma/client');
const complaintController = require('../controllers/complaint.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const { createComplaintSchema } = require('../validators/complaint.validator');

const router = express.Router();

router.use(authenticate, authorize(Role.customer));

router.post(
  '/',
  validate(createComplaintSchema),
  complaintController.createComplaint
);

router.get('/me', complaintController.getMyComplaints);

module.exports = router;
