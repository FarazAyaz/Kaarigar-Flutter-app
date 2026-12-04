const bookingService = require('../services/booking.service');
const { sendSuccess } = require('../utils/response');

async function createBooking(req, res) {
  const booking = await bookingService.createBooking(req.user.id, req.body);
  return sendSuccess(res, { booking }, 201);
}

async function getMyBookings(req, res) {
  const { tab, status } = req.validated?.query || {};
  const bookings = await bookingService.listCustomerBookings(req.user.id, {
    tab,
    status,
  });
  return sendSuccess(res, { bookings }, 200);
}

async function getIncomingBookings(req, res) {
  const { status, onlyPending } = req.validated?.query || {};
  const bookings = await bookingService.listIncomingWorkerBookings(
    req.user.id,
    { status, onlyPending }
  );
  return sendSuccess(res, { bookings }, 200);
}

async function getBookingById(req, res) {
  const booking = await bookingService.getBookingById(req.user, req.params.id);
  return sendSuccess(res, { booking }, 200);
}

async function acceptBooking(req, res) {
  const booking = await bookingService.acceptBooking(req.user.id, req.params.id);
  return sendSuccess(res, { booking }, 200);
}

async function declineBooking(req, res) {
  const booking = await bookingService.declineBooking(
    req.user.id,
    req.params.id,
    req.body
  );
  return sendSuccess(res, { booking }, 200);
}

async function markOnTheWay(req, res) {
  const booking = await bookingService.markOnTheWay(
    req.user.id,
    req.params.id,
    req.body
  );
  return sendSuccess(res, { booking }, 200);
}

async function startBooking(req, res) {
  const booking = await bookingService.startJobWithCode(
    req.user.id,
    req.params.id,
    req.body.code
  );
  return sendSuccess(res, { booking }, 200);
}

async function completeBooking(req, res) {
  const completionPhotoUrl = req.file
    ? `/uploads/completions/${req.file.filename}`
    : req.body?.completionPhotoUrl;
  const cashReceived =
    req.body?.cashReceived !== undefined && req.body?.cashReceived !== ''
      ? Number(req.body.cashReceived)
      : undefined;

  const booking = await bookingService.completeBooking(
    req.user.id,
    req.params.id,
    { cashReceived, completionPhotoUrl }
  );
  return sendSuccess(res, { booking }, 200);
}

async function cancelBooking(req, res) {
  const booking = await bookingService.cancelCustomerBooking(
    req.user.id,
    req.params.id,
    req.body || {}
  );
  return sendSuccess(res, { booking }, 200);
}

async function createOffer(req, res) {
  const result = await bookingService.createPriceOffer(
    req.user,
    req.params.id,
    req.body.amount
  );
  return sendSuccess(res, result, 201);
}

async function respondOffer(req, res) {
  const result = await bookingService.respondToOffer(
    req.user,
    req.params.id,
    req.body.action
  );
  return sendSuccess(res, result, 200);
}

async function updateStatus(req, res) {
  const booking = await bookingService.updateBookingStatus(
    req.user.id,
    req.params.id,
    req.body.status,
    req.body
  );
  return sendSuccess(res, { booking }, 200);
}

module.exports = {
  createBooking,
  getMyBookings,
  getIncomingBookings,
  getBookingById,
  acceptBooking,
  declineBooking,
  markOnTheWay,
  startBooking,
  completeBooking,
  cancelBooking,
  createOffer,
  respondOffer,
  updateStatus,
};
