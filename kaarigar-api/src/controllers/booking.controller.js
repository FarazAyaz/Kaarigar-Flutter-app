const bookingService = require('../services/booking.service');
const { sendSuccess } = require('../utils/response');

async function createBooking(req, res) {
  const booking = await bookingService.createBooking(req.user.id, req.body);
  return sendSuccess(res, { booking }, 201);
}

async function getMyBookings(req, res) {
  const status = req.validated?.query?.status;
  const bookings = await bookingService.listCustomerBookings(req.user.id, {
    status,
  });
  return sendSuccess(res, { bookings }, 200);
}

async function getIncomingBookings(req, res) {
  const status = req.validated?.query?.status;
  const bookings = await bookingService.listIncomingWorkerBookings(
    req.user.id,
    { status }
  );
  return sendSuccess(res, { bookings }, 200);
}

async function getBookingById(req, res) {
  const booking = await bookingService.getBookingById(req.user, req.params.id);
  return sendSuccess(res, { booking }, 200);
}

async function cancelBooking(req, res) {
  const booking = await bookingService.cancelCustomerBooking(
    req.user.id,
    req.params.id
  );
  return sendSuccess(res, { booking }, 200);
}

async function updateStatus(req, res) {
  const booking = await bookingService.updateBookingStatus(
    req.user.id,
    req.params.id,
    req.body.status,
    req.body.declineReason
  );
  return sendSuccess(res, { booking }, 200);
}

module.exports = {
  createBooking,
  getMyBookings,
  getIncomingBookings,
  getBookingById,
  cancelBooking,
  updateStatus,
};
