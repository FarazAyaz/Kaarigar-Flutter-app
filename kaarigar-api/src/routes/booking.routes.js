const express = require('express');
const { Role } = require('@prisma/client');
const bookingController = require('../controllers/booking.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const {
  createBookingSchema,
  listBookingsQuerySchema,
  updateBookingStatusSchema,
} = require('../validators/booking.validator');

const router = express.Router();

router.post(
  '/',
  authenticate,
  authorize(Role.customer),
  validate(createBookingSchema),
  bookingController.createBooking
);

router.get(
  '/me',
  authenticate,
  authorize(Role.customer),
  validate(listBookingsQuerySchema, 'query'),
  bookingController.getMyBookings
);

router.get(
  '/incoming',
  authenticate,
  authorize(Role.worker),
  validate(listBookingsQuerySchema, 'query'),
  bookingController.getIncomingBookings
);

router.get(
  '/:id',
  authenticate,
  bookingController.getBookingById
);

router.patch(
  '/:id/cancel',
  authenticate,
  authorize(Role.customer),
  bookingController.cancelBooking
);

router.patch(
  '/:id/status',
  authenticate,
  authorize(Role.worker),
  validate(updateBookingStatusSchema),
  bookingController.updateStatus
);

module.exports = router;
