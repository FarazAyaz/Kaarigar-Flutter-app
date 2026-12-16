const { BookingStatus } = require('@prisma/client');
const bookingService = require('../booking.service');
const aiService = require('../ai/aiService');
const { estimateFairPriceForJob } = require('../ai/priceEstimator.service');
const { mapBookingSummary, fetchRealWorkers } = require('./agentData');
const {
  CATEGORY_LABELS,
  STATUS_LABELS_UR,
  isAmbiguousHomeMechanic,
  detectCategoryFromTranscript,
  extractAreaFromText,
  extractCityFromText,
  extractComplexityFromText,
  extractDateFromText,
  formatDateFriendly,
  detectSymptomPhrase,
} = require('./textParser');

/**
 * Customer (and Admin) Voice Assistant flows.
 * Each intent lives in its own small function so it is easy to read and test.
 */

function handleForbiddenWorkerAction(urdu) {
  return {
    toolUsed: 'role_guard',
    confidence: 0.92,
    fallbackReply: urdu
      ? 'دستیابی (Availability) تبدیل کرنے کا آپشن صرف کاریگر (Worker) اکاؤنٹس کے لیے ہے۔ میں آپ کے لیے کاریگر ڈھونڈ سکتا ہوں یا آپ کی بکنگ کا حال بتا سکتا ہوں۔'
      : 'Changing job availability is only for Worker accounts. As a customer, I can help you find verified technicians, book a service, or check your bookings.',
    quickReplies: urdu
      ? ['الیکٹریشن چاہیے', 'پلمبر چاہیے', 'میری بکنگ کہاں پہنچی؟']
      : ['Need an electrician', 'Need a plumber', 'Check my booking'],
  };
}

async function handleBookingStatus({ userId, role, urdu }) {
  const rawBookings = userId
    ? await bookingService.listCustomerBookings(userId)
    : [];
  const bookings = rawBookings.slice(0, 4).map((b) => mapBookingSummary(b, role));

  const active = rawBookings.filter((b) =>
    [
      BookingStatus.pending,
      BookingStatus.accepted,
      BookingStatus.on_the_way,
      BookingStatus.in_progress,
    ].includes(b.status)
  );

  let fallbackReply;
  if (active.length > 0) {
    const latest = active[0];
    const wName = latest.worker?.user?.name || 'کاریگر';
    const statusUr = STATUS_LABELS_UR[latest.status] || latest.status;
    const etaUr =
      latest.status === BookingStatus.on_the_way && latest.etaMinutes
        ? ` تقریباً ${latest.etaMinutes} منٹ میں پہنچ جائیں گے۔`
        : '';
    const codeUr =
      latest.startCode &&
      [BookingStatus.accepted, BookingStatus.on_the_way].includes(latest.status)
        ? ` آپ کا اسٹارٹ کوڈ ${latest.startCode} ہے۔`
        : '';
    fallbackReply = urdu
      ? `آپ کی ${CATEGORY_LABELS[latest.category]?.ur || latest.category} بکنگ (${wName}) اس وقت: ${statusUr}۔${etaUr}${codeUr}`
      : `Your ${CATEGORY_LABELS[latest.category]?.en || latest.category} booking with ${wName} is currently "${latest.status.replaceAll('_', ' ')}"${latest.etaMinutes ? ` (ETA ~${latest.etaMinutes} min)` : ''}${latest.startCode ? `. Start code: ${latest.startCode}.` : '.'}`;
  } else if (rawBookings.length > 0) {
    const last = rawBookings[0];
    fallbackReply = urdu
      ? `اس وقت کوئی جاری بکنگ نہیں ہے۔ آپ کی آخری بکنگ (${last.worker?.user?.name || 'کاریگر'}) ${STATUS_LABELS_UR[last.status] || last.status}۔ کیا آپ نئی سروس بک کرنا چاہتے ہیں؟`
      : `You have no active bookings right now. Your most recent booking with ${last.worker?.user?.name || 'your technician'} is ${last.status}. Would you like to book a new service?`;
  } else {
    fallbackReply = urdu
      ? 'آپ کی ابھی کوئی بکنگ موجود نہیں ہے۔ اگر آپ کو الیکٹریشن، پلمبر یا اے سی ٹیکنیشن چاہیے تو بس بتا دیں!'
      : 'You do not have any bookings yet. Tell me which service you need and I will help you find a verified Kaarigar.';
  }

  return {
    toolUsed: 'check_customer_bookings',
    confidence: 0.94,
    bookings,
    uiAction: { type: 'open_bookings' },
    fallbackReply,
    quickReplies: urdu
      ? ['بکنگز دیکھیں', 'نئی سروس بک کریں']
      : ['View My Bookings', 'Book a new service'],
  };
}

async function handleCancelBooking({ userId, role, urdu, session }) {
  const active = userId
    ? await bookingService.listCustomerBookings(userId, { tab: 'active' })
    : [];
  const cancellable = active.filter((b) =>
    [
      BookingStatus.pending,
      BookingStatus.accepted,
      BookingStatus.on_the_way,
    ].includes(b.status)
  );
  const bookings = cancellable.slice(0, 3).map((b) => mapBookingSummary(b, role));

  if (cancellable.length === 0) {
    return {
      toolUsed: 'prepare_cancel_booking',
      confidence: 0.93,
      bookings,
      uiAction: { type: 'open_bookings' },
      fallbackReply: urdu
        ? 'آپ کی کوئی ایسی بکنگ موجود نہیں جو منسوخ کی جا سکے۔ صرف زیر التواء یا راستے والی بکنگ منسوخ ہو سکتی ہے۔'
        : 'You have no cancellable bookings right now. Only pending, accepted, or on-the-way bookings can be cancelled.',
      quickReplies: urdu
        ? ['بکنگز دیکھیں', 'نئی سروس بک کریں']
        : ['View My Bookings', 'Book a service'],
    };
  }

  const target = cancellable[0];
  const wName = target.worker?.user?.name || 'Kaarigar';
  const catUr = CATEGORY_LABELS[target.category]?.ur || target.category;
  const catEn = CATEGORY_LABELS[target.category]?.en || target.category;

  // Prepare confirmation card — booking is NEVER cancelled until user confirms
  session.pendingAction = {
    type: 'cancel_booking',
    titleEn: `Cancel booking with ${wName}?`,
    titleUr: `${wName} کے ساتھ بکنگ منسوخ کریں؟`,
    summaryEn: `${catEn} · ${target.address} (${target.status})`,
    summaryUr: `${catUr} · ${target.address}`,
    confirmLabelEn: 'Yes, Cancel Booking',
    confirmLabelUr: 'جی ہاں، منسوخ کر دیں',
    cancelLabelEn: 'Keep Booking',
    cancelLabelUr: 'نہیں، رہنے دیں',
    payload: {
      bookingId: target.id,
      reason: 'Cancelled by customer via Kaarigar Voice Assistant',
    },
  };

  return {
    toolUsed: 'prepare_cancel_booking',
    confidence: 0.93,
    needsFollowUp: true,
    bookings,
    fallbackReply: urdu
      ? `آپ کی ${catUr} بکنگ ${wName} کے ساتھ (${target.address}) موجود ہے۔ کیا آپ واقعی اسے منسوخ کرنا چاہتے ہیں؟ تصدیق کے لیے نیچے بٹن دبائیں یا "ہاں" بولیں۔`
      : `I found your ${catEn} booking with ${wName} at ${target.address}. Are you sure you want to cancel it? Tap Confirm below or say "Yes".`,
    quickReplies: urdu ? ['ہاں', 'نہیں'] : ['Yes', 'No'],
  };
}

function handleAppHelp(urdu) {
  return {
    toolUsed: 'app_help',
    confidence: 0.94,
    fallbackReply: urdu
      ? 'کاریگر ایپ استعمال کرنا بہت آسان ہے: بس مجھے بتائیں کون سا کاریگر اور کس علاقے میں چاہیے۔ میں تصدیق شدہ کاریگر دکھا دوں گا۔ بکنگ کے بعد آپ کو 4 ہندسوں کا کوڈ ملے گا جو کاریگر کے آنے پر دینا ہوتا ہے، اور کام مکمل ہونے پر نقد ادائیگی کریں۔'
      : 'Using Kaarigar is simple: tell me which service and area you need, pick a verified technician, confirm your booking, share the 4-digit start code when they arrive, and pay cash after the work is done.',
    quickReplies: urdu
      ? ['الیکٹریشن چاہیے', 'پلمبر چاہیے', 'میری بکنگ کہاں پہنچی؟']
      : ['Find an Electrician', 'Find a Plumber', 'Check my booking'],
  };
}

function handleListServices(urdu) {
  return {
    toolUsed: 'list_services',
    confidence: 0.92,
    needsFollowUp: true,
    fallbackReply: urdu
      ? 'کاریگر پر یہ 6 تصدیق شدہ سروسز دستیاب ہیں: الیکٹریشن (بجلی)، پلمبر (پانی/پائپ)، اے سی ٹیکنیشن، کارپینٹر (لکڑی)، مکینک (گاڑی/بائیک) اور پینٹر (رنگ)۔ آپ کو کون سی سروس چاہیے؟'
      : 'Kaarigar offers 6 verified home services: Electrician, Plumber, AC Technician, Carpenter, Mechanic, and Painter. Which one do you need today?',
    quickReplies: urdu
      ? ['الیکٹریشن', 'پلمبر', 'اے سی ٹیکنیشن', 'کارپینٹر', 'مکینک', 'پینٹر']
      : ['Electrician', 'Plumber', 'AC Tech', 'Carpenter', 'Mechanic', 'Painter'],
  };
}

function updateSessionSlots(session, cleanText, timezoneOffsetMinutes) {
  const wasClarifyingHomeMech =
    session.slots.needsClarification === 'home_mechanic_type';

  const detectedCat = detectCategoryFromTranscript(cleanText);
  const detectedCity = extractCityFromText(cleanText);
  const detectedArea = extractAreaFromText(cleanText);
  const detectedComplexity = extractComplexityFromText(cleanText);
  const detectedDate = extractDateFromText(cleanText, timezoneOffsetMinutes);
  const detectedSymptom = detectSymptomPhrase(cleanText);

  // Merge newly mentioned details without erasing what the user already told us
  if (detectedCat) {
    session.slots.category = detectedCat;
    if (session.slots.needsClarification === 'home_mechanic_type') {
      session.slots.needsClarification = null;
    }
  }
  if (detectedCity) {
    session.slots.city = detectedCity;
  }
  if (detectedArea) {
    session.slots.area = detectedArea;
  }
  if (detectedComplexity) {
    session.slots.complexity = detectedComplexity;
  }
  if (detectedDate) {
    session.slots.date = detectedDate;
    session.slots.urgency = 'scheduled';
  }
  if (detectedSymptom) {
    session.slots.problemDetail = detectedSymptom;
  } else if (
    (session.slots.needsClarification === 'ac_symptom' ||
      session.slots.needsClarification === 'price_scope') &&
    cleanText.length >= 3 &&
    !detectedArea
  ) {
    session.slots.problemDetail = cleanText;
    session.slots.needsClarification = null;
  }

  return { wasClarifyingHomeMech };
}

async function handleExplainBookings({ userId, role, urdu }) {
  const rawBookings = userId
    ? await bookingService.listCustomerBookings(userId)
    : [];
  const bookings = rawBookings.slice(0, 3).map((b) => mapBookingSummary(b, role));
  const latest = bookings[0] || null;

  const currentLineUr = latest
    ? ` آپ کی تازہ ترین بکنگ (${latest.workerName}) اس وقت "${STATUS_LABELS_UR[latest.status] || latest.status}" مرحلے میں ہے۔`
    : '';
  const currentLineEn = latest
    ? ` Your latest booking with ${latest.workerName} is currently "${latest.status.replaceAll('_', ' ')}".`
    : '';

  return {
    toolUsed: 'explain_customer_bookings',
    confidence: 0.94,
    bookings,
    uiAction: { type: 'open_bookings' },
    fallbackReply: urdu
      ? `بکنگ کے مراحل یہ ہیں: زیر التواء (Pending) کا مطلب کاریگر کے جواب کا انتظار ہے، قبول شدہ (Accepted) پر آپ کو 4 ہندسوں کا اسٹارٹ کوڈ ملتا ہے، راستے میں (On the Way) کا مطلب کاریگر آ رہا ہے، اور کام جاری (In Progress) کوڈ دینے کے بعد شروع ہوتا ہے۔ کام مکمل ہونے پر نقد ادائیگی کریں۔${currentLineUr}`
      : `Kaarigar booking stages work like this: Pending (waiting for worker response) → Accepted (a 4-digit Start Code is generated for you) → On the Way → In Progress (after you share the 4-digit code in person) → Completed (pay cash on completion).${currentLineEn}`,
    quickReplies: urdu
      ? ['میری بکنگ کہاں پہنچی؟', 'بکنگ منسوخ کرنی ہے', 'نئی سروس بک کریں']
      : ['Check my booking status', 'Cancel a booking', 'Book a new service'],
  };
}

async function handleExplainDiagnosis({ session, cleanText, urdu, userId }) {
  let diag = session.slots.lastDiagnosis;
  if (!diag && (session.slots.problemDetail || cleanText.length >= 8)) {
    diag = await aiService.diagnoseProblem({
      text: session.slots.problemDetail || cleanText,
      categoryHint: session.slots.category,
      locale: urdu ? 'ur' : 'en',
      userId,
    });
    session.slots.lastDiagnosis = diag;
    if (diag.category && !session.slots.category) {
      session.slots.category = diag.category;
    }
  }

  if (!diag) {
    return {
      toolUsed: 'explain_diagnosis',
      confidence: 0.85,
      needsFollowUp: true,
      fallbackReply: urdu
        ? 'پہلے مجھے اپنے گھر یا گاڑی کا مسئلہ بتائیں (مثلاً اے سی ٹھنڈا نہیں کر رہا یا پائپ لیک ہے)، پھر میں آپ کو ممکنہ وجوہات اور محفوظ حل سمجھاؤں گا۔'
        : 'Tell me what issue you are facing first (for example: AC not cooling or pipe leaking), and I will explain the possible causes and safe checks.',
      quickReplies: urdu
        ? ['اے سی ٹھنڈا نہیں کر رہا', 'پانی کا پائپ لیک ہے', 'بجلی ٹرپ ہو رہی ہے']
        : ['AC is not cooling', 'Water pipe is leaking', 'Electricity keeps tripping'],
    };
  }

  const causes = urdu
    ? (diag.possibleCausesUr || []).slice(0, 2).join('؛ ')
    : (diag.possibleCausesEn || []).slice(0, 2).join('; ');
  const safeCheck = urdu
    ? (diag.safeBasicChecksUr || [])[0] || ''
    : (diag.safeBasicChecksEn || [])[0] || '';
  const catLabel = CATEGORY_LABELS[diag.category]?.[urdu ? 'ur' : 'en'] || diag.category;

  const fallbackReply = diag.safetyAlert?.isDangerous
    ? (urdu ? diag.safetyAlert.warningUr : diag.safetyAlert.warningEn)
    : urdu
      ? `ابتدائی تشخیص (${diag.issueTitleUr || diag.issueTitle}): ممکنہ وجوہات میں ${causes} شامل ہیں۔${safeCheck ? ` محفوظ بنیادی چیک: ${safeCheck}` : ''} یہ حتمی تشخیص نہیں؛ درست معائنے کے لیے تصدیق شدہ ${catLabel} درکار ہے۔ کیا میں اس کام کی متوقع قیمت (PKR) بتاؤں؟`
      : `Preliminary diagnosis (${diag.issueTitleEn || diag.issueTitle}): possible causes include ${causes}.${safeCheck ? ` Safe check you can do: ${safeCheck}` : ''} This is preliminary guidance — an in-person inspection by a verified ${catLabel} is recommended. Would you like a Fair Price Estimate (PKR) for this job?`;

  return {
    toolUsed: 'explain_diagnosis',
    confidence: 0.92,
    diagnosis: diag,
    uiAction: {
      type: 'open_diagnosis',
      category: diag.category,
      initialText: session.slots.problemDetail || cleanText,
    },
    fallbackReply,
    quickReplies: urdu
      ? ['کتنا خرچہ آئے گا؟', 'تصدیق شدہ کاریگر دکھاؤ', 'AI تشخیص کھولیں']
      : ['Estimate fair price', 'Find verified workers', 'Open AI Diagnosis'],
  };
}

async function handlePriceEstimate({
  session,
  cleanText,
  timezoneOffsetMinutes,
  urdu,
}) {
  updateSessionSlots(session, cleanText, timezoneOffsetMinutes);

  const category = session.slots.category || session.slots.lastDiagnosis?.category || null;
  const lastDiag = session.slots.lastDiagnosis;
  const problem =
    session.slots.problemDetail ||
    (cleanText.length >= 12 ? cleanText : '') ||
    lastDiag?.issueTitleEn ||
    '';

  if (!category) {
    session.slots.needsClarification = 'price_scope';
    return {
      toolUsed: 'ask_price_category',
      confidence: 0.78,
      needsFollowUp: true,
      fallbackReply: urdu
        ? 'متوقع قیمت بتانے کے لیے بتائیں کہ کس سروس کا کام کروانا ہے؟ (الیکٹریشن، پلمبر، اے سی، کارپینٹر، مکینک یا پینٹر)'
        : 'Which service do you want a preliminary PKR price estimate for — Electrician, Plumber, AC Technician, Carpenter, Mechanic, or Painter?',
      quickReplies: urdu
        ? ['اے سی مرمت / گیس', 'پلمبر (پائپ / نلکا)', 'الیکٹریشن (پنکھا / بریکر)', 'کارپینٹر']
        : ['AC repair / gas', 'Plumber (pipe / tap)', 'Electrician (fan / breaker)', 'Carpenter'],
    };
  }

  const estimate = await estimateFairPriceForJob({
    category,
    problemDescription: problem,
    diagnosisTitle: lastDiag?.issueTitleEn || lastDiag?.issueTitle || '',
    diagnosisSummary: lastDiag?.summaryEn || lastDiag?.explanation || '',
    city: session.slots.city || 'Islamabad',
    area: session.slots.area || '',
    complexity: session.slots.complexity || null,
    locale: urdu ? 'ur' : 'en',
  });

  session.slots.lastPriceEstimate = estimate;

  if (!estimate.canEstimate) {
    session.slots.needsClarification = 'price_scope';
    const q = estimate.followUpQuestions?.[0];
    return {
      toolUsed: 'estimate_fair_price',
      confidence: 0.8,
      needsFollowUp: true,
      priceEstimate: estimate,
      fallbackReply: urdu
        ? (q?.questionUr || estimate.reliabilityNoticeUr)
        : (q?.questionEn || estimate.reliabilityNoticeEn),
      quickReplies: urdu
        ? (q?.quickAnswersUr || ['اے سی ٹھنڈا نہیں کر رہا', 'نلکا لیک ہے'])
        : (q?.quickAnswersEn || ['AC not cooling', 'Leaking tap repair']),
    };
  }

  session.slots.needsClarification = null;
  const catLabel = CATEGORY_LABELS[category]?.[urdu ? 'ur' : 'en'] || category;
  const laborPartEn = estimate.laborCost
    ? ` (labor PKR ${estimate.laborCost.min}–${estimate.laborCost.max}${estimate.materialCost ? `, possible parts PKR ${estimate.materialCost.min}–${estimate.materialCost.max}` : ''})`
    : '';
  const laborPartUr = estimate.laborCost
    ? ` (مزدوری ${estimate.laborCost.min}–${estimate.laborCost.max} روپے${estimate.materialCost ? `، ممکنہ پرزے ${estimate.materialCost.min}–${estimate.materialCost.max} روپے` : ''})`
    : '';

  const askAreaFollowUp = !session.slots.area;
  const fallbackReply = urdu
    ? `${catLabel} کے کام کا ابتدائی اندازہ ${estimate.expectedRangeLabel} ہے${laborPartUr}۔ یہ حتمی قیمت نہیں، اصل لاگت کاریگر کے معائنے کے بعد طے ہوگی۔${askAreaFollowUp ? ' آپ کس علاقے میں ہیں تاکہ میں قریبی تصدیق شدہ کاریگر دکھا سکوں؟' : ` کیا میں ${session.slots.area} میں تصدیق شدہ کاریگر دکھاؤں؟`}`
    : `Preliminary estimate for ${catLabel} is ${estimate.expectedRangeLabel}${laborPartEn}. This is not a confirmed worker quote — final price may change after on-site inspection.${askAreaFollowUp ? ' Which area are you in so I can refine this and find verified workers?' : ` Would you like me to find verified ${catLabel}s in ${session.slots.area}?`}`;

  return {
    toolUsed: 'estimate_fair_price',
    confidence: 0.93,
    needsFollowUp: askAreaFollowUp,
    priceEstimate: estimate,
    fallbackReply,
    quickReplies: askAreaFollowUp
      ? ['G-10', 'F-8', 'Saddar', 'Bahria Town']
      : (urdu
          ? ['تصدیق شدہ کاریگر دکھاؤ', 'بکنگ کرنی ہے']
          : ['Show verified workers', 'Book a technician']),
  };
}

async function handleSearchDirectory({
  session,
  cleanText,
  timezoneOffsetMinutes,
  urdu,
}) {
  updateSessionSlots(session, cleanText, timezoneOffsetMinutes);
  const { category, city, area } = session.slots;

  const workers = await fetchRealWorkers({
    category,
    city,
    area,
    strictLocation: Boolean(city || area),
  });

  const catUr = category ? CATEGORY_LABELS[category]?.ur || category : 'تصدیق شدہ کاریگر';
  const catEn = category ? CATEGORY_LABELS[category]?.en || category : 'verified technician';
  const locLabel = [area, city].filter(Boolean).join(', ');

  if (workers.length === 0) {
    return {
      toolUsed: 'search_workers',
      confidence: 0.9,
      needsFollowUp: true,
      workers: [],
      fallbackReply: urdu
        ? `معذرت، ${locLabel || 'اس علاقے'} میں ابھی کوئی تصدیق شدہ ${catUr} نہیں ملا۔ کیا میں اسلام آباد/راولپنڈی کے دوسرے سیکٹرز میں تلاش کروں؟`
        : `No verified ${catEn} matched ${locLabel || 'that filter'} right now. Would you like me to check nearby sectors in Islamabad or Rawalpindi?`,
      quickReplies: ['G-10', 'G-11', 'F-8', 'Saddar', 'Bahria Town'],
    };
  }

  const top = workers[0];
  const fallbackReply = urdu
    ? `${locLabel ? `${locLabel} کے لیے ` : ''}${workers.length} تصدیق شدہ ${catUr} ملے ہیں — مثلاً ${top.name} (${top.area}، ریٹ ${top.rate} روپے، ریٹنگ ${top.avgRating}★، ${top.isAvailable ? 'ابھی دستیاب' : 'شیڈول بکنگ'})۔ آپ کسی بھی کاریگر کو منتخب کر کے بک کر سکتے ہیں۔`
    : `Found ${workers.length} verified ${catEn}(s)${locLabel ? ` for ${locLabel}` : ''} — top match: ${top.name} (${top.area}, PKR ${top.rate}, ${top.avgRating}★, ${top.isAvailable ? 'Available now' : 'By schedule'}). Tap a worker card below or tell me your area to book.`;

  return {
    toolUsed: 'search_workers',
    confidence: 0.93,
    workers,
    uiAction: { type: 'open_search', category, area },
    fallbackReply,
    quickReplies: urdu
      ? ['بکنگ کرنی ہے', 'کتنا خرچہ آئے گا؟', 'میری بکنگ کہاں پہنچی؟']
      : ['Help me book', 'Estimate fair price', 'Check my booking'],
  };
}

async function buildDiagnosisResponse({
  session,
  userId,
  category,
  area,
  problem,
  cleanText,
  workers,
  urdu,
}) {
  const diag = await aiService.diagnoseProblem({
    text: problem || cleanText,
    categoryHint: category,
    locale: urdu ? 'ur' : 'en',
    userId,
  });
  session.slots.lastDiagnosis = diag;
  const resolvedCat = diag.category || category || 'electrician';
  session.slots.category = resolvedCat;

  const catUr = CATEGORY_LABELS[resolvedCat]?.ur || resolvedCat;
  const catEn = CATEGORY_LABELS[resolvedCat]?.en || resolvedCat;
  const uiAction = {
    type: 'open_diagnosis',
    category: resolvedCat,
    initialText: problem || cleanText,
  };

  // Emergency safety hazard ALWAYS takes top priority
  if (diag.safetyAlert?.isDangerous) {
    const nums = (diag.safetyAlert.emergencyNumbers || []).join(' / ');
    return {
      toolUsed: 'ai_diagnose',
      confidence: 0.96,
      diagnosis: diag,
      workers,
      uiAction,
      fallbackReply: urdu
        ? `⚠️ ${diag.safetyAlert.titleUr}: ${diag.safetyAlert.warningUr} ہنگامی نمبرز: ${nums}۔ محفوظ ہونے کے بعد مستند ${catUr} سے معائنہ کروائیں۔`
        : `⚠️ ${diag.safetyAlert.titleEn}: ${diag.safetyAlert.warningEn} Emergency numbers: ${nums}. Arrange an in-person ${catEn} inspection only once the area is safe.`,
      quickReplies: urdu
        ? ['AI تشخیص کھولیں', 'تصدیق شدہ کاریگر دکھاؤ']
        : ['Open AI Diagnosis', 'Find verified workers'],
    };
  }

  const causeEn = (diag.possibleCausesEn || [])[0] || '';
  const causeUr = (diag.possibleCausesUr || [])[0] || '';

  if (!area) {
    return {
      toolUsed: 'ai_diagnose',
      confidence: 0.86,
      needsFollowUp: true,
      diagnosis: diag,
      workers,
      uiAction,
      fallbackReply: urdu
        ? `ابتدائی تشخیص: ${diag.issueTitleUr || diag.issueTitle}${causeUr ? ` (ممکنہ وجہ: ${causeUr})` : ''}۔ اس کے لیے ${catUr} بہتر رہے گا۔ آپ کس علاقے میں رہتے ہیں؟`
        : `Preliminary check: ${diag.issueTitleEn || diag.issueTitle}${causeEn ? ` (possible cause: ${causeEn})` : ''}. Recommended trade: ${catEn}. Which area in Islamabad or Rawalpindi are you in?`,
      quickReplies: ['G-10', 'G-11', 'F-8', 'I-8', 'Saddar', 'Bahria Town', 'کتنا خرچہ آئے گا؟'],
    };
  }

  const top = workers[0];
  const fallbackReply = urdu
    ? (top
        ? `ابتدائی تشخیص: ${diag.issueTitleUr || diag.issueTitle}۔ ${area} میں تصدیق شدہ ${catUr} ${top.name} موجود ہیں (ریٹ ${top.rate} روپے، ریٹنگ ${top.avgRating}★)۔ کیا میں بکنگ تیار کروں یا پہلے متوقع قیمت کا اندازہ بتاؤں؟`
        : `ابتدائی تشخیص: ${diag.issueTitleUr || diag.issueTitle}۔ کیا آپ متوقع قیمت کا اندازہ دیکھنا چاہتے ہیں یا AI تشخیص اسکرین کھولیں؟`)
    : (top
        ? `Preliminary check: ${diag.issueTitleEn || diag.issueTitle}. Verified ${catEn} ${top.name} is available near ${top.area} (PKR ${top.rate}, ${top.avgRating}★). Would you like to book or check a Fair Price Estimate first?`
        : `Preliminary check: ${diag.issueTitleEn || diag.issueTitle}. Would you like a Fair Price Estimate or to open full AI Diagnosis?`);

  return {
    toolUsed: 'ai_diagnose',
    confidence: 0.92,
    diagnosis: diag,
    workers,
    uiAction,
    fallbackReply,
    quickReplies: urdu
      ? ['کتنا خرچہ آئے گا؟', 'بکنگ کرنی ہے', 'تشخیص سمجھاؤ']
      : ['Estimate fair price', 'Book technician', 'Explain diagnosis'],
  };
}

function buildReadyToBookResponse({
  session,
  category,
  area,
  dateIso,
  problem,
  workers,
  urdu,
}) {
  const catUr = CATEGORY_LABELS[category]?.ur || category;
  const catEn = CATEGORY_LABELS[category]?.en || category;
  const availWorker = workers.find((w) => w.isAvailable) || workers[0] || null;
  const desc =
    problem ||
    (urdu ? `${catUr} کی سروس (${area})` : `${catEn} service needed in ${area}`);
  const address = `${area}, Islamabad / Rawalpindi`;
  const dateStrUr = dateIso ? `، وقت ${formatDateFriendly(dateIso, true)}` : '';
  const dateStrEn = dateIso ? ` for ${formatDateFriendly(dateIso, false)}` : '';

  if (availWorker && availWorker.isAvailable) {
    session.slots.workerId = availWorker.id;
    session.slots.workerName = availWorker.name;
    session.pendingAction = {
      type: 'create_booking',
      titleEn: `Book ${availWorker.name}?`,
      titleUr: `${availWorker.name} کو بک کریں؟`,
      summaryEn: `${catEn} · ${availWorker.area} · PKR ${availWorker.rate}${dateStrEn}\nAddress: ${address}`,
      summaryUr: `${catUr} · ${availWorker.area} · ${availWorker.rate} روپے${dateStrUr}\nپتہ: ${address}`,
      confirmLabelEn: 'Confirm Booking',
      confirmLabelUr: 'جی ہاں، بکنگ پکی کریں',
      cancelLabelEn: 'Browse Others',
      cancelLabelUr: 'دوسرے کاریگر دیکھیں',
      payload: {
        workerId: availWorker.id,
        category,
        area,
        address,
        description: desc.length >= 6 ? desc : `${catEn} service in ${area}`,
        scheduledDate: dateIso,
        urgency: dateIso ? 'scheduled' : 'today',
      },
    };
    return {
      toolUsed: 'search_workers',
      confidence: 0.93,
      needsFollowUp: true,
      workers,
      fallbackReply: urdu
        ? `${area} کے لیے تصدیق شدہ ${catUr} ${availWorker.name} دستیاب ہیں (ریٹ ${availWorker.rate} روپے، ریٹنگ ${availWorker.avgRating}★)${dateStrUr}۔ کیا میں آپ کی بکنگ پکی کر دوں؟ تصدیق کے لیے نیچے بٹن دبائیں یا "ہاں" بولیں۔`
        : `I found verified ${catEn} ${availWorker.name} (${availWorker.area}, PKR ${availWorker.rate}, ${availWorker.avgRating}★)${dateStrEn}. Tap Confirm Booking below or say "Yes" to send the request.`,
      quickReplies: urdu
        ? ['ہاں، بکنگ پکی کریں', 'دوسرے کاریگر دیکھیں']
        : ['Yes, confirm', 'Show all workers'],
    };
  }

  if (availWorker) {
    return {
      toolUsed: 'search_workers',
      confidence: 0.93,
      workers,
      uiAction: { type: 'open_search', category, area },
      fallbackReply: urdu
        ? `${area} کے قریب ${workers.length} تصدیق شدہ ${catUr} ملے ہیں (جیسے ${availWorker.name}، ریٹ ${availWorker.rate} روپے)، لیکن ابھی کوئی فوری فارغ نہیں۔ آپ لسٹ دیکھ کر وقت طے کر سکتے ہیں۔`
        : `I found ${workers.length} verified ${catEn}(s) near ${area} (such as ${availWorker.name}, PKR ${availWorker.rate}), though none are marked Available right now. You can browse the list below.`,
      quickReplies: urdu ? ['کاریگر دیکھیں'] : ['Show Matching Kaarigars'],
    };
  }

  return {
    toolUsed: 'search_workers',
    confidence: 0.93,
    workers,
    fallbackReply: urdu
      ? `معذرت، ${area} میں ابھی کوئی تصدیق شدہ ${catUr} دستیاب نہیں ملا۔ کیا آپ اسلام آباد/راولپنڈی کے دوسرے علاقوں میں دیکھنا چاہیں گے؟`
      : `Sorry, no verified ${catEn} was found in ${area} right now. Would you like to see verified workers in nearby sectors?`,
    quickReplies: ['G-10', 'F-8', 'Saddar', 'Bahria Town'],
  };
}

async function handleServiceRequest({
  intent,
  userId,
  cleanText,
  timezoneOffsetMinutes,
  urdu,
  session,
}) {
  // Step 1: Clarify ambiguous "ghar ke liye mechanic" before assuming car mechanic
  if (isAmbiguousHomeMechanic(cleanText) && !session.slots.category) {
    session.slots.needsClarification = 'home_mechanic_type';
    return {
      toolUsed: 'clarify_home_mechanic',
      confidence: 0.8,
      needsFollowUp: true,
      fallbackReply: urdu
        ? 'جی بالکل! آپ کو کس چیز کا مکینک چاہیے؟ اے سی، بجلی/فریج، یا گاڑی/بائیک کا؟'
        : 'Sure! What kind of mechanic do you need — AC, electrical/appliance, or car/bike?',
      quickReplies: urdu
        ? ['اے سی کا', 'بجلی / فریج کا', 'گاڑی / بائیک کا']
        : ['AC Technician', 'Electrician / Appliance', 'Car / Bike Mechanic'],
    };
  }

  // Step 2: Merge any new slots (trade, city, area, date, symptom) into session memory
  const { wasClarifyingHomeMech } = updateSessionSlots(
    session,
    cleanText,
    timezoneOffsetMinutes
  );
  const { category, city, area, date: dateIso, problemDetail: problem } = session.slots;

  // Step 3: If we still don't know which service they need, ask one simple question
  if (!category) {
    return {
      toolUsed: 'ask_service_category',
      confidence: 0.45,
      needsFollowUp: true,
      fallbackReply: urdu
        ? 'جی ضرور! آپ کو کون سی سروس چاہیے؟ الیکٹریشن، پلمبر، اے سی ٹیکنیشن، کارپینٹر، مکینک یا پینٹر؟'
        : 'I can help you book! Which service do you need — Electrician, Plumber, AC Technician, Carpenter, Mechanic, or Painter?',
      quickReplies: urdu
        ? ['الیکٹریشن', 'پلمبر', 'اے سی ٹیکنیشن', 'کارپینٹر', 'مکینک', 'پینٹر']
        : ['Electrician', 'Plumber', 'AC Tech', 'Carpenter', 'Mechanic', 'Painter'],
    };
  }

  // Step 4: Look up REAL verified workers from PostgreSQL
  const workers = await fetchRealWorkers({ category, city, area });

  if (intent === 'diagnose') {
    return buildDiagnosisResponse({
      session,
      userId,
      category,
      area,
      problem,
      cleanText,
      workers,
      urdu,
    });
  }

  // Follow-up step after clarifying "ghar ke liye mechanic" -> "AC ka"
  if (wasClarifyingHomeMech && category === 'ac' && !problem) {
    session.slots.needsClarification = 'ac_symptom';
    return {
      toolUsed: 'search_workers',
      confidence: 0.85,
      needsFollowUp: true,
      workers,
      fallbackReply: urdu
        ? 'سمجھ گیا، اے سی کے لیے۔ کیا اے سی ٹھنڈا نہیں کر رہا یا بالکل آن نہیں ہو رہا؟'
        : 'Got it, AC service. Is your AC not cooling, or not turning on at all?',
      quickReplies: urdu
        ? ['ٹھنڈا نہیں کر رہا', 'آن نہیں ہو رہا', 'پانی ٹپک رہا ہے']
        : ['Not cooling', 'Not turning on', 'Water leaking'],
    };
  }

  // Step 5: Ask for area if missing (never ask again once known)
  if (!area) {
    const catUr = CATEGORY_LABELS[category]?.ur || category;
    const catEn = CATEGORY_LABELS[category]?.en || category;
    const dateHintUr = dateIso ? ` (${formatDateFriendly(dateIso, true)} کے لیے)` : '';
    const dateHintEn = dateIso ? ` for ${formatDateFriendly(dateIso, false)}` : '';
    return {
      toolUsed: 'search_workers',
      confidence: dateIso ? 0.82 : 0.72,
      needsFollowUp: true,
      workers,
      fallbackReply: urdu
        ? `جی بالکل، ${catUr}${dateHintUr} کے لیے${workers.length > 0 ? ` ہمارے پاس ${workers.length} تصدیق شدہ کاریگر موجود ہیں` : ''}۔ آپ کس علاقے میں رہتے ہیں؟ (مثلاً G-10، F-8، صدر یا بحریہ ٹاؤن)`
        : `Got it — ${catEn}${dateHintEn}${workers.length > 0 ? ` (${workers.length} verified pros available)` : ''}. Which area in Islamabad or Rawalpindi are you in?`,
      quickReplies: ['G-10', 'G-11', 'F-8', 'I-8', 'Saddar', 'Bahria Town', 'DHA'],
    };
  }

  // Step 6: Both category & area are known -> offer confirmation-gated booking!
  return buildReadyToBookResponse({
    session,
    category,
    area,
    dateIso,
    problem,
    workers,
    urdu,
  });
}

async function handleCustomerTurn({
  intent,
  userId,
  role,
  cleanText,
  timezoneOffsetMinutes,
  urdu,
  session,
}) {
  if (intent === 'customer_forbidden_worker_action') {
    return handleForbiddenWorkerAction(urdu);
  }
  if (intent === 'booking_status') {
    return handleBookingStatus({ userId, role, urdu });
  }
  if (intent === 'explain_bookings') {
    return handleExplainBookings({ userId, role, urdu });
  }
  if (intent === 'cancel_booking') {
    return handleCancelBooking({ userId, role, urdu, session });
  }
  if (intent === 'price_estimate') {
    return handlePriceEstimate({
      session,
      cleanText,
      timezoneOffsetMinutes,
      urdu,
    });
  }
  if (intent === 'explain_diagnosis') {
    return handleExplainDiagnosis({ session, cleanText, urdu, userId });
  }
  if (intent === 'search_directory') {
    return handleSearchDirectory({
      session,
      cleanText,
      timezoneOffsetMinutes,
      urdu,
    });
  }
  if (intent === 'app_help') {
    return handleAppHelp(urdu);
  }
  if (intent === 'list_services') {
    return handleListServices(urdu);
  }
  return handleServiceRequest({
    intent,
    userId,
    cleanText,
    timezoneOffsetMinutes,
    urdu,
    session,
  });
}

module.exports = {
  handleCustomerTurn,
};
