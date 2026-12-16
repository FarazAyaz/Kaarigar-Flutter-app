const { Role } = require('@prisma/client');
const AppError = require('../../utils/AppError');
const bookingService = require('../booking.service');
const workerService = require('../worker.service');
const { getOrCreateSession, appendMessage } = require('./sessionStore');
const { mapBookingSummary } = require('./agentData');

/**
 * Explicit Confirmation Executor (POST /agent/confirm).
 *
 * Security rule: The voice agent NEVER creates a booking, cancels a booking,
 * or changes worker availability on its own. It always prepares a pending
 * action first, and executes it here ONLY after explicit user confirmation,
 * re-checking role and ownership every time.
 */

function buildActionResponse({
  session,
  user,
  actionType,
  replyText,
  executed,
  cancelled = false,
  extra = {},
}) {
  appendMessage(session, 'assistant', replyText);
  return {
    sessionId: session.sessionId,
    role: user.role,
    executed,
    ...(cancelled ? { cancelled: true } : {}),
    actionType,
    ...extra,
    replyText,
    pendingAction: null,
    messages: session.messages,
    source: 'tool',
  };
}

async function executeCreateBooking({ session, user, merged, urdu }) {
  if (user.role !== Role.customer && user.role !== Role.admin) {
    throw new AppError(
      'Only customer accounts can create service bookings.',
      403
    );
  }

  const workerId = typeof merged.workerId === 'string' ? merged.workerId.trim() : '';
  const address =
    typeof merged.address === 'string' && merged.address.trim().length >= 5
      ? merged.address.trim()
      : merged.area
        ? `${merged.area}, Islamabad / Rawalpindi`
        : '';
  const description =
    typeof merged.description === 'string' && merged.description.trim().length >= 6
      ? merged.description.trim()
      : 'Home service requested via Kaarigar Voice Assistant';

  if (!workerId) {
    throw new AppError('Please select a verified worker to confirm booking.', 400);
  }
  if (!address) {
    throw new AppError('Please provide your address or area before confirming.', 400);
  }

  const scheduledDate = merged.scheduledDate
    ? new Date(merged.scheduledDate)
    : undefined;
  const booking = await bookingService.createBooking(user.id, {
    workerId,
    description,
    address,
    urgency: merged.urgency || (scheduledDate ? 'scheduled' : 'today'),
    scheduledDate:
      scheduledDate &&
      !Number.isNaN(scheduledDate.getTime()) &&
      scheduledDate.getTime() > Date.now()
        ? scheduledDate
        : undefined,
  });

  session.pendingAction = null;
  const wName = booking.worker?.user?.name || 'کاریگر';
  const replyText = urdu
    ? `مبارک ہو! آپ کی بکنگ درخواست ${wName} کو بھیج دی گئی ہے۔ آپ "بکنگز" ٹیب میں اس کا اسٹیٹس دیکھ سکتے ہیں۔`
    : `Your booking request has been sent to ${wName}! You can track it live in your Bookings tab.`;

  const summary = mapBookingSummary(booking, user.role);
  return buildActionResponse({
    session,
    user,
    actionType: 'create_booking',
    replyText,
    executed: true,
    extra: {
      booking: summary,
      bookings: [summary],
      uiAction: { type: 'open_bookings', bookingId: booking.id },
    },
  });
}

async function executeCancelBooking({ session, user, merged, urdu }) {
  if (user.role !== Role.customer && user.role !== Role.admin) {
    throw new AppError('Only customers can cancel their bookings here.', 403);
  }

  const bookingId =
    typeof merged.bookingId === 'string' ? merged.bookingId.trim() : '';
  if (!bookingId) {
    throw new AppError('Booking ID is required to cancel.', 400);
  }

  // Ownership is strictly re-checked inside bookingService.cancelCustomerBooking
  const updated = await bookingService.cancelCustomerBooking(user.id, bookingId, {
    reason:
      typeof merged.reason === 'string' && merged.reason.trim().length > 0
        ? merged.reason.trim()
        : 'Cancelled by customer via Kaarigar Voice Assistant',
  });

  session.pendingAction = null;
  const replyText = urdu
    ? `آپ کی بکنگ (${updated.worker?.user?.name || 'کاریگر'}) کامیابی سے منسوخ کر دی گئی ہے۔`
    : `Your booking with ${updated.worker?.user?.name || 'your technician'} has been cancelled.`;

  const summary = mapBookingSummary(updated, user.role);
  return buildActionResponse({
    session,
    user,
    actionType: 'cancel_booking',
    replyText,
    executed: true,
    extra: {
      booking: summary,
      bookings: [summary],
      uiAction: { type: 'open_bookings', bookingId: updated.id },
    },
  });
}

async function executeUpdateAvailability({ session, user, merged, urdu }) {
  if (user.role !== Role.worker) {
    throw new AppError('Only worker accounts can update job availability.', 403);
  }

  if (typeof merged.isAvailable !== 'boolean') {
    throw new AppError('Valid isAvailable boolean is required.', 400);
  }

  // Verified & active-job rules are enforced inside workerService.setMyAvailability
  const updatedAvail = await workerService.setMyAvailability(
    user.id,
    merged.isAvailable
  );

  session.pendingAction = null;
  const replyText = urdu
    ? (updatedAvail.isAvailable
        ? 'بہت خوب! اب آپ کام کے لیے دستیاب (آن لائن) ہیں۔ نئی درخواستیں آتے ہی آپ کو اطلاع مل جائے گی۔'
        : 'ٹھیک ہے، آپ اب آف لائن ہو گئے ہیں۔ جب کام کے لیے تیار ہوں تو دوبارہ آن لائن ہو جائیے گا۔')
    : (updatedAvail.isAvailable
        ? 'You are now Available (Online) for new job requests!'
        : 'You are now Offline. Switch back to Available whenever you are ready for jobs.');

  return buildActionResponse({
    session,
    user,
    actionType: 'update_availability',
    replyText,
    executed: true,
    extra: {
      availability: updatedAvail,
      uiAction: { type: 'refresh_worker' },
    },
  });
}

async function confirmPendingAction({
  sessionId,
  actionType,
  confirm,
  locale = 'ur-PK',
  payload = {},
  user,
}) {
  if (!user || !user.id) {
    throw new AppError('Authentication required.', 401);
  }

  const urdu =
    typeof locale === 'string' && locale.toLowerCase().startsWith('ur');
  const session = getOrCreateSession(user.id, sessionId, false);
  const pending = session.pendingAction;

  if (!confirm) {
    session.pendingAction = null;
    const replyText = urdu
      ? 'ٹھیک ہے، کوئی تبدیلی نہیں کی گئی۔ اگر کچھ اور مدد چاہیے تو بتائیے۔'
      : 'Okay, cancelled — no changes were made. Let me know if you need anything else.';
    return buildActionResponse({
      session,
      user,
      actionType,
      replyText,
      executed: false,
      cancelled: true,
    });
  }

  // Merge session pending payload with any validated overrides
  const merged = {
    ...(pending && pending.type === actionType ? pending.payload : {}),
    ...(payload || {}),
  };

  if (actionType === 'create_booking') {
    return executeCreateBooking({ session, user, merged, urdu });
  }
  if (actionType === 'cancel_booking') {
    return executeCancelBooking({ session, user, merged, urdu });
  }
  if (actionType === 'update_availability') {
    return executeUpdateAvailability({ session, user, merged, urdu });
  }

  throw new AppError(`Unsupported actionType: ${actionType}`, 400);
}

module.exports = {
  confirmPendingAction,
};
