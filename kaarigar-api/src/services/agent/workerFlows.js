const { BookingStatus, Role } = require('@prisma/client');
const bookingService = require('../booking.service');
const workerService = require('../worker.service');
const verificationService = require('../verification.service');
const { mapBookingSummary } = require('./agentData');
const { CATEGORY_LABELS, formatDateFriendly } = require('./textParser');

/**
 * Worker-only Voice Assistant flows.
 * Strictly isolated from customer booking actions.
 */

function handleWorkerForbidden(urdu) {
  return {
    toolUsed: 'role_guard',
    confidence: 0.9,
    fallbackReply: urdu
      ? 'آپ کاریگر اکاؤنٹ سے لاگ ان ہیں۔ سروس بک یا منسوخ کرنے کے لیے کسٹمر اکاؤنٹ استعمال کریں۔ میں آپ کے آنے والے کام، شیڈول، یا دستیابی (Availability) میں مدد کر سکتا ہوں۔'
      : 'You are signed in as a Worker. Customer booking actions require a customer account. I can help you check your upcoming jobs, work schedule, or update your availability.',
    quickReplies: urdu
      ? ['آنے والے کام بتاؤ', 'میرا شیڈول', 'دستیابی بدلو', 'کام مکمل کیسے کروں؟']
      : ['My upcoming jobs', 'Work schedule', 'Update availability', 'How to complete a job'],
  };
}

async function handleWorkerAvailability({ userId, cleanText, urdu, session }) {
  const avail = await workerService.getMyAvailability(userId).catch((e) => ({
    error: e.message,
  }));

  if (avail.error) {
    return {
      toolUsed: 'get_worker_availability',
      confidence: 0.94,
      fallbackReply: urdu
        ? 'پہلے اپنا کاریگر پروفائل مکمل کریں، پھر آپ اپنی دستیابی تبدیل کر سکیں گے۔'
        : avail.error,
      quickReplies: urdu ? ['آنے والے کام بتاؤ'] : ['My upcoming jobs'],
    };
  }

  if (!avail.isVerified) {
    return {
      toolUsed: 'get_worker_availability',
      confidence: 0.94,
      fallbackReply: urdu
        ? 'آپ کا اکاؤنٹ ابھی ایڈمن سے تصدیق (Verified) نہیں ہوا۔ تصدیق مکمل ہونے کے بعد آپ آن لائن دستیاب ہو سکیں گے۔'
        : 'Your profile is not verified by an admin yet. You can switch to Available once verification is approved.',
      quickReplies: urdu
        ? ['آنے والے کام بتاؤ', 'کام مکمل کیسے کروں؟']
        : ['My upcoming jobs', 'How to complete a job'],
    };
  }

  if (avail.hasActiveJob) {
    return {
      toolUsed: 'get_worker_availability',
      confidence: 0.94,
      uiAction: { type: 'open_worker_jobs' },
      fallbackReply: urdu
        ? 'آپ کا ایک کام اس وقت جاری ہے، اس لیے آپ ابھی نئے کام کے لیے دستیاب نہیں ہو سکتے۔ موجودہ کام مکمل کرنے کے بعد دوبارہ دستیاب ہو جائیے گا۔'
        : 'You currently have an active job in progress, so your status stays Busy until you mark it complete.',
      quickReplies: urdu
        ? ['کام مکمل کیسے کروں؟', 'آنے والے کام بتاؤ']
        : ['How to complete a job', 'My upcoming jobs'],
    };
  }

  // Decide whether the worker wants to go Online or Offline (default: toggle current state)
  const lower = cleanText.toLowerCase();
  const wantsOnline =
    /\b(online|available|free|on|chalu)\b|آن\s*لائن|دستیاب|فارغ/.test(lower);
  const wantsOffline =
    /\b(offline|busy|off|band)\b|آف\s*لائن|مصروف|بند/.test(lower);

  let targetAvailable = !avail.isAvailable;
  if (wantsOnline && !wantsOffline) targetAvailable = true;
  else if (wantsOffline) targetAvailable = false;

  let fallbackReply;
  if (targetAvailable === avail.isAvailable) {
    fallbackReply = urdu
      ? (avail.isAvailable
          ? 'آپ پہلے ہی کام کے لیے دستیاب (آن لائن) ہیں۔ کیا آپ آف لائن ہونا چاہتے ہیں؟'
          : 'آپ پہلے ہی آف لائن ہیں۔ کیا آپ کام کے لیے دستیاب (آن لائن) ہونا چاہتے ہیں؟')
      : (avail.isAvailable
          ? 'You are already Available (Online). Would you like to switch to Offline instead?'
          : 'You are already Offline. Would you like to go Available (Online) for jobs?');
    targetAvailable = !avail.isAvailable;
  } else {
    fallbackReply = urdu
      ? (targetAvailable
          ? 'آپ ابھی آف لائن ہیں۔ کیا میں آپ کو کام کے لیے دستیاب (آن لائن) کر دوں؟ تصدیق کے لیے نیچے بٹن دبائیں یا "ہاں" بولیں۔'
          : 'آپ ابھی کام کے لیے دستیاب ہیں۔ کیا میں آپ کو آف لائن کر دوں؟ تصدیق کے لیے نیچے بٹن دبائیں یا "ہاں" بولیں۔')
      : (targetAvailable
          ? 'You are currently Offline. Confirm if you want me to mark you Available for incoming jobs.'
          : 'You are currently Available. Confirm if you want me to switch you Offline.');
  }

  // Never change availability automatically — always require explicit confirmation
  session.pendingAction = {
    type: 'update_availability',
    titleEn: targetAvailable ? 'Go Available (Online)?' : 'Switch to Offline?',
    titleUr: targetAvailable ? 'کام کے لیے دستیاب ہوں؟' : 'آف لائن ہو جائیں؟',
    summaryEn: targetAvailable
      ? 'Customers will be able to find and book you immediately.'
      : 'You will pause receiving new job requests until you switch back.',
    summaryUr: targetAvailable
      ? 'گاہک آپ کو دیکھ سکیں گے اور نئے کام کی درخواست بھیج سکیں گے۔'
      : 'آپ کو نئے کام کی درخواستیں آنا رک جائیں گی۔',
    confirmLabelEn: targetAvailable ? 'Yes, Go Available' : 'Yes, Go Offline',
    confirmLabelUr: targetAvailable ? 'جی ہاں، دستیاب کر دیں' : 'جی ہاں، آف لائن کر دیں',
    cancelLabelEn: 'Cancel',
    cancelLabelUr: 'نہیں، رہنے دیں',
    payload: { isAvailable: targetAvailable },
  };

  return {
    toolUsed: 'get_worker_availability',
    confidence: 0.94,
    needsFollowUp: true,
    fallbackReply,
    quickReplies: urdu ? ['ہاں', 'نہیں'] : ['Yes', 'No'],
  };
}

function handleWorkerCompleteHelp(urdu) {
  return {
    toolUsed: 'worker_complete_help',
    confidence: 0.94,
    fallbackReply: urdu
      ? 'کام مکمل کرنے کا طریقہ آسان ہے: جب آپ گاہک کے گھر پہنچیں تو گاہک سے 4 ہندسوں کا اسٹارٹ کوڈ لے کر کام شروع کریں۔ کام ختم ہونے پر نقد رقم وصول کریں، "کام مکمل کریں" (Mark Complete) بٹن دبائیں اور پھر دوبارہ دستیاب (Available) ہو جائیں۔'
      : 'To complete a job: mark "On the way", ask the customer for their 4-digit start code when you arrive to begin work, collect cash when finished, tap "Mark Complete", and switch back to Available.',
    quickReplies: urdu
      ? ['آنے والے کام بتاؤ', 'دستیابی بدلو']
      : ['My upcoming jobs', 'Update availability'],
  };
}

function handleWorkerHelp(urdu) {
  return {
    toolUsed: 'worker_help',
    confidence: 0.92,
    fallbackReply: urdu
      ? 'کاریگر ایپ میں آپ ہوم اسکرین سے آن لائن ہو سکتے ہیں، نئی درخواست قبول یا مسترد کر سکتے ہیں، گاہک سے بات کر سکتے ہیں اور کام مکمل ہونے پر نقد رقم وصول کر سکتے ہیں۔ آپ مجھ سے اپنے کام، شیڈول یا دستیابی کے بارے میں پوچھ سکتے ہیں۔'
      : 'On the Kaarigar worker app you can switch Available from Home, accept or decline incoming requests, chat with customers, and enter their 4-digit start code when arriving.',
    quickReplies: urdu
      ? ['آنے والے کام بتاؤ', 'دستیابی بدلو', 'کام مکمل کیسے کروں؟']
      : ['My upcoming jobs', 'Update availability', 'How to complete a job'],
  };
}

async function handleWorkerBookings({ userId, urdu }) {
  const rawBookings = await bookingService.listIncomingWorkerBookings(userId);
  const pending = rawBookings.filter((b) => b.status === BookingStatus.pending);
  const active = rawBookings.filter((b) =>
    [
      BookingStatus.accepted,
      BookingStatus.on_the_way,
      BookingStatus.in_progress,
    ].includes(b.status)
  );
  const completed = rawBookings.filter((b) => b.status === BookingStatus.completed);
  const bookings = [...active, ...pending, ...completed]
    .slice(0, 4)
    .map((b) => mapBookingSummary(b, Role.worker));

  let fallbackReply;
  if (active.length > 0) {
    const job = active[0];
    const when = formatDateFriendly(job.scheduledDate, urdu);
    fallbackReply = urdu
      ? `آپ کا اس وقت 1 جاری کام ہے: ${job.customer?.name || 'گاہک'} کا (${job.address})، وقت ${when}۔ اس کے علاوہ ${pending.length} نئی درخواستیں منتظر ہیں۔`
      : `You have 1 active job with ${job.customer?.name || 'a customer'} at ${job.address} (${when}), plus ${pending.length} pending request(s).`;
  } else if (pending.length > 0) {
    const first = pending[0];
    fallbackReply = urdu
      ? `آپ کے پاس ${pending.length} نئی کام کی درخواستیں ہیں۔ سب سے پہلے ${first.customer?.name || 'گاہک'} کی درخواست ہے (${first.address})۔ آپ "کام" (Jobs) ٹیب سے قبول کر سکتے ہیں۔`
      : `You have ${pending.length} incoming request(s). The latest is from ${first.customer?.name || 'a customer'} at ${first.address}. Open your Jobs tab to accept or decline.`;
  } else {
    fallbackReply = urdu
      ? `اس وقت کوئی نیا یا جاری کام نہیں ہے۔ آپ اب تک ${completed.length} کام مکمل کر چکے ہیں۔ کیا آپ اپنی دستیابی چیک یا تبدیل کرنا چاہتے ہیں؟`
      : `You have no pending or active jobs right now (${completed.length} completed overall). Would you like to check or update your availability?`;
  }

  return {
    toolUsed: 'get_worker_bookings',
    confidence: 0.92,
    bookings,
    uiAction: { type: 'open_worker_jobs' },
    fallbackReply,
    quickReplies: urdu
      ? ['دستیابی بدلو', 'کام مکمل کیسے کروں؟']
      : ['Update availability', 'How to complete a job'],
  };
}

async function handleWorkerProfileAndVerification({ userId, urdu }) {
  const [profile, verification] = await Promise.all([
    workerService.getMyProfile(userId),
    verificationService.getMyVerificationStatus(userId),
  ]);

  if (!profile) {
    return {
      toolUsed: 'get_worker_profile_verification',
      confidence: 0.95,
      uiAction: { type: 'open_worker_profile' },
      fallbackReply: urdu
        ? 'آپ کا کاریگر پروفائل ابھی مکمل نہیں ہے۔ پہلے "پروفائل" ٹیب میں جا کر اپنا شعبہ، علاقہ، ریٹ اور مہارت درج کریں، پھر شناختی کارڈ (CNIC) تصدیق کے لیے جمع کروائیں۔'
        : 'Your worker profile is not set up yet. Open the Profile tab to add your trade, service area, skills, and rate, then submit your CNIC for admin verification.',
      quickReplies: urdu
        ? ['ایپ استعمال کیسے کروں؟', 'کام مکمل کیسے کروں؟']
        : ['How to use worker app', 'How to complete a job'],
    };
  }

  const tradeUr = CATEGORY_LABELS[profile.category]?.ur || profile.category;
  const tradeEn = CATEGORY_LABELS[profile.category]?.en || profile.category;
  const verStatus = verification.status;
  const remark = verification.adminRemark ? ` (${verification.adminRemark})` : '';

  let verLineUr;
  let verLineEn;
  if (profile.isVerified || verStatus === 'approved') {
    verLineUr = 'آپ کا اکاؤنٹ تصدیق شدہ (Verified) ہے اور گاہک آپ کو تلاش کر سکتے ہیں۔';
    verLineEn = 'Your account is Verified and visible to customers in search.';
  } else if (verStatus === 'pending') {
    verLineUr = 'آپ کی شناختی تصدیق کی درخواست ایڈمن کے پاس زیر جائزہ (Pending) ہے۔ منظوری کے بعد Verified بیج لگ جائے گا۔';
    verLineEn = 'Your CNIC verification request is currently Pending admin review. You will earn the Verified badge once approved.';
  } else if (verStatus === 'rejected') {
    verLineUr = `آپ کی پچھلی تصدیقی درخواست مسترد (Rejected) ہوئی تھی${remark}۔ براہ کرم پروفائل ٹیب سے واضح شناختی کارڈ کے ساتھ دوبارہ درخواست جمع کروائیں۔`;
    verLineEn = `Your last verification request was Rejected${remark}. Please submit a clear CNIC scan again from your Profile tab.`;
  } else {
    verLineUr = 'آپ نے ابھی تصدیق کی درخواست جمع نہیں کروائی۔ Verified بیج اور آن لائن ہونے کے لیے پروفائل ٹیب سے شناختی کارڈ جمع کروائیں۔';
    verLineEn = 'You have not submitted a verification request yet. Submit your CNIC from the Profile tab to get Verified and go Available.';
  }

  // Never include raw CNIC numbers or private document URLs in chat summary
  const workerProfileSummary = {
    category: profile.category,
    city: profile.city || 'Islamabad',
    area: profile.area,
    rate: profile.rate,
    isVerified: Boolean(profile.isVerified),
    isAvailable: Boolean(profile.isAvailable),
    verificationStatus: verStatus,
    adminRemark: verification.adminRemark || null,
    jobsCompleted: profile.jobsCompleted || 0,
    avgRating: profile.avgRating || 0,
  };

  return {
    toolUsed: 'get_worker_profile_verification',
    confidence: 0.95,
    workerProfileSummary,
    uiAction: { type: 'open_worker_profile' },
    fallbackReply: urdu
      ? `آپ کا پروفائل: ${tradeUr} (${profile.area}، ریٹ ${profile.rate} روپے، ریٹنگ ${profile.avgRating || 0}★)۔ ${verLineUr}`
      : `Your profile: ${tradeEn} in ${profile.area} (PKR ${profile.rate}/visit, ${profile.avgRating || 0}★). ${verLineEn}`,
    quickReplies: urdu
      ? ['آنے والے کام بتاؤ', 'دستیابی بدلو', 'کام مکمل کیسے کروں؟']
      : ['My upcoming jobs', 'Update availability', 'How to complete a job'],
  };
}

async function handleWorkerBookingStatuses({ userId, urdu }) {
  const rawBookings = await bookingService.listIncomingWorkerBookings(userId);
  const bookings = rawBookings.slice(0, 3).map((b) => mapBookingSummary(b, Role.worker));

  return {
    toolUsed: 'explain_worker_booking_statuses',
    confidence: 0.94,
    bookings,
    uiAction: { type: 'open_worker_jobs' },
    fallbackReply: urdu
      ? 'کاریگر بکنگ کے مراحل: نئی درخواست (Pending) کو آپ قبول یا مسترد کر سکتے ہیں۔ قبول کرنے (Accepted) کے بعد "راستے میں" (On the Way) مارک کریں، گاہک کے گھر پہنچ کر گاہک سے 4 ہندسوں کا اسٹارٹ کوڈ لے کر کام شروع (In Progress) کریں، اور کام ختم ہونے پر نقد رقم لے کر مکمل (Completed) کر دیں۔'
      : 'Worker job stages: Pending (new request to Accept or Decline) → Accepted (you become Busy for other jobs) → On the Way (share ETA) → In Progress (enter the 4-digit Start Code from the customer upon arrival) → Completed (collect cash and mark complete to go Available again).',
    quickReplies: urdu
      ? ['آنے والے کام بتاؤ', 'دستیابی بدلو', 'میری تصدیق کا اسٹیٹس']
      : ['My upcoming jobs', 'Update availability', 'My verification status'],
  };
}

async function handleWorkerTurn({ intent, userId, cleanText, urdu, session }) {
  if (intent === 'worker_forbidden_customer_action') {
    return handleWorkerForbidden(urdu);
  }
  if (intent === 'worker_profile_verification') {
    return handleWorkerProfileAndVerification({ userId, urdu });
  }
  if (intent === 'worker_booking_statuses') {
    return handleWorkerBookingStatuses({ userId, urdu });
  }
  if (intent === 'worker_availability') {
    return handleWorkerAvailability({ userId, cleanText, urdu, session });
  }
  if (intent === 'worker_complete_help') {
    return handleWorkerCompleteHelp(urdu);
  }
  if (intent === 'worker_help') {
    return handleWorkerHelp(urdu);
  }
  return handleWorkerBookings({ userId, urdu });
}

module.exports = {
  handleWorkerTurn,
};
