const express = require('express');
const { Role } = require('@prisma/client');
const bookingController = require('../controllers/booking.controller');
const chatController = require('../controllers/chat.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const { chatRateLimiter } = require('../middleware/rateLimiter');
const { voiceUpload, completionUpload } = require('../middleware/upload');
const {
  createBookingSchema,
  listBookingsQuerySchema,
  updateBookingStatusSchema,
  declineBookingSchema,
  onTheWaySchema,
  startBookingSchema,
  completeBookingSchema,
  cancelBookingSchema,
  createOfferSchema,
} = require('../validators/booking.validator');
const {
  listMessagesQuerySchema,
  sendMessageSchema,
} = require('../validators/chat.validator');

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

router.get('/:id', authenticate, bookingController.getBookingById);

router.patch(
  '/:id/accept',
  authenticate,
  authorize(Role.worker),
  bookingController.acceptBooking
);

router.patch(
  '/:id/decline',
  authenticate,
  authorize(Role.worker),
  validate(declineBookingSchema),
  bookingController.declineBooking
);

router.patch(
  '/:id/on-the-way',
  authenticate,
  authorize(Role.worker),
  validate(onTheWaySchema),
  bookingController.markOnTheWay
);

router.post(
  '/:id/start',
  authenticate,
  authorize(Role.worker),
  validate(startBookingSchema),
  bookingController.startBooking
);

router.patch(
  '/:id/complete',
  authenticate,
  authorize(Role.worker),
  completionUpload.single('completionPhoto'),
  validate(completeBookingSchema),
  bookingController.completeBooking
);

router.patch(
  '/:id/cancel',
  authenticate,
  authorize(Role.customer),
  validate(cancelBookingSchema),
  bookingController.cancelBooking
);

router.post(
  '/:id/offers',
  authenticate,
  authorize(Role.customer, Role.worker),
  validate(createOfferSchema),
  bookingController.createOffer
);

// Booking chat & voice notes (polling-based, participant-only)
router.get(
  '/:id/messages',
  authenticate,
  validate(listMessagesQuerySchema, 'query'),
  chatController.listMessages
);

router.post(
  '/:id/messages',
  authenticate,
  authorize(Role.customer, Role.worker),
  chatRateLimiter,
  voiceUpload.single('audio'),
  validate(sendMessageSchema),
  chatController.sendMessage
);

router.patch(
  '/:id/messages/read',
  authenticate,
  authorize(Role.customer, Role.worker),
  chatController.markRead
);

// Backward-compatible status update endpoint
router.patch(
  '/:id/status',
  authenticate,
  authorize(Role.worker),
  validate(updateBookingStatusSchema),
  bookingController.updateStatus
);

module.exports = router;
