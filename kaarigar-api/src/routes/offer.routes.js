const express = require('express');
const { Role } = require('@prisma/client');
const bookingController = require('../controllers/booking.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const { respondOfferSchema } = require('../validators/booking.validator');

const router = express.Router();

router.patch(
  '/:id',
  authenticate,
  authorize(Role.customer, Role.worker),
  validate(respondOfferSchema),
  bookingController.respondOffer
);

module.exports = router;
