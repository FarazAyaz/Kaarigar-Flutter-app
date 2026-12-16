const { Role } = require('@prisma/client');

/**
 * Language, entity, and intent parsing helpers for Urdu, Roman Urdu,
 * English, and mixed Urdu-English voice transcripts.
 */

const CATEGORY_LABELS = {
  electrician: { en: 'Electrician', ur: 'الیکٹریشن' },
  plumber: { en: 'Plumber', ur: 'پلمبر' },
  ac: { en: 'AC Technician', ur: 'اے سی ٹیکنیشن' },
  carpenter: { en: 'Carpenter', ur: 'کارپینٹر' },
  mechanic: { en: 'Mechanic', ur: 'مکینک' },
  painter: { en: 'Painter', ur: 'پینٹر' },
};

const STATUS_LABELS_UR = {
  pending: 'زیر التواء (کاریگر کے جواب کا انتظار ہے)',
  accepted: 'قبول ہو چکی ہے',
  on_the_way: 'کاریگر راستے میں ہیں',
  in_progress: 'کام جاری ہے',
  completed: 'مکمل ہو چکی ہے',
  declined: 'مسترد ہو گئی',
  cancelled: 'منسوخ ہو چکی ہے',
  expired: 'وقت ختم ہو گیا',
};

const KNOWN_AREAS = [
  { canonical: 'G-10', patterns: [/\bg[-\s]?10\b/i, /جی[\s-]?10/, /جی[\s-]?دس/] },
  { canonical: 'G-11', patterns: [/\bg[-\s]?11\b/i, /جی[\s-]?11/, /جی[\s-]?گیارہ/] },
  { canonical: 'F-8', patterns: [/\bf[-\s]?8\b/i, /ایف[\s-]?8/, /ایف[\s-]?آٹھ/] },
  { canonical: 'I-8', patterns: [/\bi[-\s]?8\b/i, /آئی[\s-]?8/, /آئی[\s-]?آٹھ/] },
  { canonical: 'Saddar', patterns: [/\bsaddar\b/i, /\bsadar\b/i, /صدر/] },
  {
    canonical: 'Bahria Town',
    patterns: [/\bbahria(?:\s+town)?\b/i, /بحریہ(?:\s+ٹاؤن)?/],
  },
  {
    canonical: 'Satellite Town',
    patterns: [/\bsatellite(?:\s+town)?\b/i, /سیٹلائٹ(?:\s+ٹاؤن)?/],
  },
  {
    canonical: 'DHA',
    patterns: [/\bdha\b/i, /\bdefence\b/i, /ڈی[\s-]?ایچ[\s-]?اے/, /ڈیفنس/],
  },
];

// Matches other Islamabad sectors like E-11, F-10, G-9, H-12, I-10
const EXTRA_ISLAMABAD_SECTOR_REGEX = /\b([efghi])[-\s]?(\d{1,2})\b/i;

// Single source of truth for matching spoken words to Kaarigar's 6 trades
const CATEGORY_RULES = [
  {
    category: 'ac',
    latin: /\b(ac|air\s*condition\w*|split\s*ac|inverter\s*ac|compressor|cooling|gas\s*refill|thanda)\b/i,
    urdu: /(اے\s*سی|ایئر\s*کنڈیشنر|ٹھنڈا|کولنگ)/,
  },
  {
    category: 'mechanic',
    latin: /\b(mechanic|car|bike|motorcycle|engine|brake|clutch|battery|radiator|tyre|tire|puncture|gaari|gadi)\b/i,
    urdu: /(مکینک|گاڑی|بائیک|انجن|بریک)/,
  },
  {
    category: 'electrician',
    latin: /\b(electrician|electrical|wiring|ups|inverter|breaker|switch|socket|fan|light|short\s*circuit|bijli|bijli\s*wala|fridge|refrigerator|washing\s*machine)\b/i,
    urdu: /(الیکٹریشن|بجلی|تار|یو\s*پی\s*ایس|پنکھا|سوئچ|فریج|واشنگ\s*مشین)/,
  },
  {
    category: 'plumber',
    latin: /\b(plumber|plumbing|pipe|leak|leaking|tap|faucet|water\s*motor|tank|geyser|drain|sink|washroom|nal|nalka|paani|pani)\b/i,
    urdu: /(پلمبر|پائپ|نل|پانی|ٹینکی|لیک|گیزر|موٹر)/,
  },
  {
    category: 'carpenter',
    latin: /\b(carpenter|carpentry|wood|wooden|door|lock|hinge|cabinet|cupboard|wardrobe|furniture|table|chair|bed|lakri|darwaza)\b/i,
    urdu: /(کارپینٹر|بڑھئی|لکڑی|دروازہ|الماری|فرنیچر)/,
  },
  {
    category: 'painter',
    latin: /\b(painter|paint|painting|wall|ceiling|distemper|polish|whitewash|rang|deewar|diwar)\b/i,
    urdu: /(پینٹر|رنگ|پینٹ|دیوار|پالش)/,
  },
];

function hasUrduScript(text) {
  return /[\u0600-\u06FF]/.test(text || '');
}

function hasRomanUrduSignals(text) {
  return /\b(mujhe|mjhe|mera|meri|mere|chahiye|chahie|chahye|kharab|bhej|bhejo|batao|bataen|kahan|pohanchi|pohanch|karni|karna|chahta|chahti|hoon|hun|hai|hain|kal|aaj|parso|subah|shaam|bhai|ghar|kaam|bijli|paani|pani|nalka|thanda|nahi|nhi|kar|do|mein|se|ke|liye|apni|apna|kya|kaise|madad|bula|bulao|haan|han|ji|jee|theek|thik)\b/i.test(
    text || ''
  );
}

/**
 * Decides whether the assistant should reply in Urdu script.
 * Even when app locale is ur-PK, if the user speaks a clear English sentence
 * (like "I need a plumber near my home"), we reply in English.
 */
function shouldRespondInUrdu(locale, transcript) {
  if (hasUrduScript(transcript)) return true;
  if (hasRomanUrduSignals(transcript)) return true;
  if (typeof locale === 'string' && locale.toLowerCase().startsWith('ur')) {
    const looksPureEnglish =
      /\b(i need|i want|please|where is|check my|cancel my|update my|how do i|help me|near my home|available)\b/i.test(
        transcript || ''
      );
    return !looksPureEnglish;
  }
  return false;
}

/**
 * In Pakistan, users often say "ghar ke liye mechanic" when they actually mean
 * an AC technician or appliance electrician (not a car mechanic). Returning true
 * tells the customer flow to ask a quick clarifying question first.
 */
function isAmbiguousHomeMechanic(text) {
  const lower = (text || '').toLowerCase();
  const mentionsMechanic = /\bmechanic\b|مکینک/.test(lower);
  const mentionsHome = /\b(ghar|home|house|appliance|domestic)\b|گھر/.test(lower);
  const mentionsVehicle =
    /\b(car|bike|motorcycle|gaari|gadi|engine|brake|clutch|tyre|tire|puncture|battery)\b|گاڑی|بائیک/.test(
      lower
    );
  const mentionsSpecificTrade =
    /\b(ac|air\s*condition|fridge|refrigerator|washing\s*machine|plumber|electrician|carpenter|painter)\b|اے\s*سی|فریج|پلمبر|الیکٹریشن/.test(
      lower
    );
  return mentionsMechanic && mentionsHome && !mentionsVehicle && !mentionsSpecificTrade;
}

function detectCategoryFromTranscript(text) {
  const lower = (text || '').toLowerCase();
  if (isAmbiguousHomeMechanic(text)) return null;

  for (const rule of CATEGORY_RULES) {
    if (rule.latin.test(lower) || rule.urdu.test(text || '')) {
      return rule.category;
    }
  }
  return null;
}

function extractAreaFromText(text) {
  for (const candidate of KNOWN_AREAS) {
    if (candidate.patterns.some((p) => p.test(text))) {
      return candidate.canonical;
    }
  }
  const sectorMatch = (text || '').match(EXTRA_ISLAMABAD_SECTOR_REGEX);
  if (sectorMatch) {
    return `${sectorMatch[1].toUpperCase()}-${sectorMatch[2]}`;
  }
  return null;
}

function extractCityFromText(text) {
  const raw = text || '';
  if (/\b(rawalpindi|pindi|rwp)\b/i.test(raw) || /(راولپنڈی|پنڈی)/.test(raw)) {
    return 'Rawalpindi';
  }
  if (/\b(islamabad|isb)\b/i.test(raw) || /(اسلام\s*آباد)/.test(raw)) {
    return 'Islamabad';
  }
  return null;
}

function extractComplexityFromText(text) {
  const raw = text || '';
  if (
    /\b(complex|major|complete|full|multi|multiple|overhaul|replace\s*all)\b/i.test(raw) ||
    /(پیچیدہ|بڑا\s*کام|مکمل\s*تبدیلی)/.test(raw)
  ) {
    return 'complex';
  }
  if (
    /\b(simple|minor|small|basic|quick\s*check|inspect\s*only)\b/i.test(raw) ||
    /(معمولی|چھوٹا\s*کام|آسان|صرف\s*چیک)/.test(raw)
  ) {
    return 'simple';
  }
  if (/\b(standard|normal|regular)\b/i.test(raw) || /(عام\s*مرمت)/.test(raw)) {
    return 'standard';
  }
  return null;
}

/**
 * Parses spoken relative dates & times (e.g. "kal", "tomorrow 11am", "shaam 5 baje")
 * into a future UTC ISO timestamp using the user's timezone offset (default PKT UTC+5).
 */
function extractDateFromText(text, timezoneOffsetMinutes = 300) {
  const lower = (text || '').toLowerCase();
  const offsetMs = (timezoneOffsetMinutes || 300) * 60 * 1000;
  const nowUtc = new Date();
  const localNow = new Date(nowUtc.getTime() + offsetMs);

  let dayOffset = null;
  if (/\b(day after tomorrow|parso|parson)\b/i.test(lower) || /پرسوں/.test(text)) {
    dayOffset = 2;
  } else if (/\b(tomorrow|kal)\b/i.test(lower) || /کل/.test(text)) {
    dayOffset = 1;
  } else if (/\b(today|aaj|aj)\b/i.test(lower) || /آج/.test(text)) {
    dayOffset = 0;
  }

  let hour = null;
  let minute = 0;
  // Why `(?<!-)`? So sector names like "G-10" or "F-8" are NOT mistaken for "10 o'clock"
  const timeMatch =
    lower.match(/(?<!-)\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|baje|bje)\b/) ||
    (text || '').match(/(?<!-)\b(\d{1,2})(?::(\d{2}))?\s*(بجے)/) ||
    lower.match(/\bat\s+(\d{1,2})(?::(\d{2}))?\b/);

  if (timeMatch) {
    let parsedHour = Number.parseInt(timeMatch[1], 10);
    minute = timeMatch[2] ? Number.parseInt(timeMatch[2], 10) : 0;
    const meridiem = (timeMatch[3] || '').toLowerCase();
    if (parsedHour >= 1 && parsedHour <= 23 && minute >= 0 && minute <= 59) {
      if (meridiem === 'pm' && parsedHour < 12) parsedHour += 12;
      if (meridiem === 'am' && parsedHour === 12) parsedHour = 0;
      if (!meridiem || meridiem === 'baje' || meridiem === 'bje' || meridiem === 'بجے') {
        if (/(evening|shaam|sham|شام|night|raat|رات)/i.test(text) && parsedHour < 12) {
          parsedHour += 12;
        } else if (/(afternoon|dopehar|دوپہر)/i.test(text) && parsedHour < 8) {
          parsedHour += 12;
        }
      }
      hour = parsedHour;
    }
  } else if (/(morning|subah|صبح)/i.test(text)) {
    hour = 10;
  } else if (/(afternoon|dopehar|دوپہر)/i.test(text)) {
    hour = 14;
  } else if (/(evening|shaam|sham|شام)/i.test(text)) {
    hour = 17;
  }

  if (dayOffset === null && hour === null) return null;

  const targetDayOffset = dayOffset ?? 1;
  const targetHour = hour ?? 11;
  const targetLocal = new Date(
    Date.UTC(
      localNow.getUTCFullYear(),
      localNow.getUTCMonth(),
      localNow.getUTCDate() + targetDayOffset,
      targetHour,
      minute,
      0,
      0
    )
  );
  const targetUtc = new Date(targetLocal.getTime() - offsetMs);
  if (targetUtc.getTime() > nowUtc.getTime() + 5 * 60 * 1000) {
    return targetUtc.toISOString();
  }
  // If user asked for a time "today" that already passed, schedule for tomorrow
  if (dayOffset === 0) {
    return new Date(targetUtc.getTime() + 24 * 60 * 60 * 1000).toISOString();
  }
  return null;
}

function normalizeDate(raw) {
  if (!raw || typeof raw !== 'string') return null;
  const parsed = new Date(raw.trim());
  if (Number.isNaN(parsed.getTime())) return null;
  if (parsed.getTime() <= Date.now() + 5 * 60 * 1000) return null;
  return parsed.toISOString();
}

function formatDateFriendly(iso, urdu) {
  if (!iso) return '';
  try {
    return new Date(iso).toLocaleString(urdu ? 'en-PK' : 'en-US', {
      weekday: 'short',
      month: 'short',
      day: 'numeric',
      hour: 'numeric',
      minute: '2-digit',
      timeZone: 'Asia/Karachi',
    });
  } catch (_) {
    return iso;
  }
}

function detectSymptomPhrase(text) {
  const lower = (text || '').toLowerCase();
  if (
    /(cooling\s*nahi|thanda\s*nahi|not\s*cooling|garam\s*hawa|ٹھنڈا\s*نہیں|کولنگ\s*نہیں|on\s*nahi|bilkul\s*band|chalu\s*nahi|paani\s*tapak|leaking|spark|short\s*circuit|noise|awaz|kharab|broken|not\s*working|masla|خراب|مسئلہ|آواز|ٹپک)/.test(
      lower
    )
  ) {
    return text.trim();
  }
  return null;
}

function isAffirmative(text) {
  return /^(yes|yeah|yep|ok|okay|sure|confirm|book it|do it|haan|han|ji|jee|ji haan|jee haan|kar do|theek hai|thik hai|bilkul|ہاں|جی|جی ہاں|کر دو|ٹھیک ہے|تصدیق)$/i.test(
    (text || '').trim()
  );
}

function isNegative(text) {
  return /^(no|nope|cancel|stop|dont|don't|nahi|nhi|mat karo|rehne do|نہیں|رہنے دو|مت کرو)$/i.test(
    (text || '').trim()
  );
}

/**
 * Classifies what the user wants to do while respecting role boundaries
 * (so customers cannot run worker availability toggles, and workers cannot
 * run customer booking flows).
 */
function classifyIntent(text, { role, session }) {
  const lower = (text || '').toLowerCase();

  const wantsAvailability =
    /\b(availability|available|online|offline|busy|free|dastiyab|dastyab|duty)\b/i.test(
      lower
    ) ||
    /(دستیاب|آن\s*لائن|آف\s*لائن|مصروف|فارغ)/.test(text);

  const wantsWorkerCompleteHelp =
    /(complete\s*a?\s*job|mark\s*complete|kaam\s*(khatam|complete|mukammal)|start\s*code|کام\s*مکمل|کام\s*ختم|اسٹارٹ\s*کوڈ)/i.test(
      text
    );

  const wantsWorkerSchedule =
    /(work\s*schedule|my\s*schedule|upcoming\s*booking|aaj\s*ke\s*kaam|mere\s*kaam|meri\s*bookings?\s*batao|nayi\s*request|کام\s*کا\s*شیڈول|آج\s*کے\s*کام|آنے\s*والے\s*کام|نئی\s*درخواست)/i.test(
      text
    );

  const wantsCancelBooking =
    /(cancel\s*(my\s*)?booking|booking\s*cancel|booking\s*khatam|بکنگ\s*منسوخ|منسوخ\s*کرنی|کینسل)/i.test(
      text
    );

  const wantsBookingStatus =
    /(booking\s*(ka\s*)?status|booking\s*kahan|kahan\s*tak\s*pohanch|kab\s*aaye?ga|track\s*(my\s*)?booking|where\s*is\s*my\s*(worker|booking|plumber|electrician|technician)|my\s*booking|بکنگ\s*کہاں|بکنگ\s*کا\s*اسٹیٹس|میری\s*بکنگ|کہاں\s*تک\s*پہنچی)/i.test(
      text
    );

  const wantsAppHelp =
    /(how\s*(to|do\s*i)\s*use|how\s*does\s*(this|kaarigar)\s*work|app\s*kaise|istemal\s*kaise|madad\s*chahiye|help\s*me\s*use|ایپ\s*کیسے|استعمال\s*کیسے)/i.test(
      text
    );

  const wantsListServices =
    /(what\s*services|which\s*services|kya\s*services|kaun\s*si\s*service|کون\s*سی\s*سروس|کیا\s*سروس)/i.test(
      text
    );

  const wantsWorkerProfileOrVerification =
    /(verification\s*status|my\s*verification|cnic\s*status|verified\s*(kyun|kab|status)|my\s*worker\s*profile|profile\s*status|mera\s*profile|meri\s*verification|میری\s*تصدیق|ویریفکیشن|پروفائل\s*اسٹیٹس|میرا\s*پروفائل)/i.test(
      text
    );

  const wantsExplainBookingStatus =
    /(what\s*does\s*(pending|accepted|on\s*the\s*way|in\s*progress|start\s*code)\s*mean|explain\s*booking\s*status|understand\s*(my\s*|existing\s*)?bookings?|booking\s*statuses|start\s*code\s*(kya|kaise)|اسٹارٹ\s*کوڈ\s*کیا|بکنگ\s*اسٹیٹس\s*کا\s*مطلب|بکنگ\s*سمجھاؤ)/i.test(
      text
    );

  const wantsPriceEstimate =
    /(fair\s*price|price\s*estimate|estimated?\s*(price|cost)|how\s*much\s*(will|does|for)|cost\s*estimate|kitna\s*kharcha|kharcha\s*kitna|kitne\s*paise|kitni\s*qeemat|rate\s*kya\s*hoga|کتنا\s*خرچہ|خرچہ\s*کتنا|قیمت\s*کا\s*اندازہ|کتنے\s*پیسے|اندازاً\s*قیمت)/i.test(
      text
    );

  const wantsExplainDiagnosis =
    /(explain\s*(the\s*|my\s*)?diagnosis|understand\s*(ai\s*)?diagnosis|what\s*does\s*(this\s*)?diagnosis\s*mean|possible\s*causes|safe\s*checks|tashkhees\s*samjhao|تشخیص\s*سمجھاؤ|تشخیص\s*کا\s*مطلب)/i.test(
      text
    );

  const wantsPureWorkerSearch =
    /(show\s*(me\s*)?(verified\s*|available\s*)?(workers?|technicians?|electricians?|plumbers?|carpenters?|mechanics?|painters?)|find\s*(verified\s*)?(workers?|technicians?|electricians?|plumbers?|carpenters?|mechanics?|painters?)|list\s*(verified\s*)?workers|verified\s*workers?\s*(in|dikhao|batao)|تصدیق\s*شدہ\s*کاریگر|کاریگر\s*دکھاؤ)/i.test(
      text
    );

  const wantsDiagnose =
    /(diagnose|what.?s\s*wrong|broken|not\s*working|not\s*cooling|cooling\s*nahi|thanda\s*nahi|making\s*noise|leaking|spark|kharab|masla|خراب|مسئلہ|ٹھنڈا\s*نہیں|پانی\s*ٹپک)/i.test(
      text
    );

  const wantsBookOrSearch =
    /(book|bula|bhej|chahiye|chahie|need|want|find|search|send|mechanic|electrician|plumber|carpenter|painter|\bac\b|الیکٹریشن|پلمبر|مکینک|کارپینٹر|پینٹر|اے\s*سی|چاہیے|بھیج|بک)/i.test(
      text
    );

  if (role === Role.worker) {
    if (wantsWorkerProfileOrVerification) return 'worker_profile_verification';
    if (wantsAvailability) return 'worker_availability';
    if (wantsWorkerCompleteHelp) return 'worker_complete_help';
    if (wantsExplainBookingStatus) return 'worker_booking_statuses';
    if (wantsWorkerSchedule || wantsBookingStatus) return 'worker_bookings';
    if (wantsAppHelp) return 'worker_help';
    if (
      wantsCancelBooking ||
      wantsPriceEstimate ||
      wantsExplainDiagnosis ||
      wantsBookOrSearch ||
      wantsDiagnose
    ) {
      return 'worker_forbidden_customer_action';
    }
    return 'worker_bookings';
  }

  // Customer / Admin role
  if (
    (wantsAvailability && !wantsBookOrSearch && !wantsPureWorkerSearch) ||
    wantsWorkerProfileOrVerification
  ) {
    return 'customer_forbidden_worker_action';
  }
  if (wantsCancelBooking) return 'cancel_booking';
  if (wantsExplainBookingStatus) return 'explain_bookings';
  if (wantsBookingStatus) return 'booking_status';
  if (wantsPriceEstimate || session.slots.needsClarification === 'price_scope') {
    return 'price_estimate';
  }
  if (wantsExplainDiagnosis) return 'explain_diagnosis';
  if (wantsAppHelp) return 'app_help';
  if (wantsListServices) return 'list_services';
  if (wantsPureWorkerSearch) return 'search_directory';

  // Keep continuing an active clarification (e.g. user answering "AC ka" or "Cooling nahi kar raha")
  if (session.slots.needsClarification) {
    return wantsDiagnose ? 'diagnose' : 'book';
  }

  if (wantsDiagnose) return 'diagnose';
  if (/(book|bula|bhej|schedule|send|chahiye|chahie|بلا|بک|بھیج|چاہیے)/i.test(text)) {
    return 'book';
  }
  if (session.slots.category && (extractAreaFromText(text) || extractDateFromText(text))) {
    return 'book';
  }
  return 'search';
}

// Legacy single-turn parser kept exported for backward compatibility
function fallbackParseTranscript({ transcript, locale, timezoneOffsetMinutes }) {
  const text = (transcript || '').trim();
  const category = detectCategoryFromTranscript(text);
  const area = extractAreaFromText(text);
  const dateIso = extractDateFromText(text, timezoneOffsetMinutes);
  const urdu = shouldRespondInUrdu(locale, text);

  let confidence = 0.25;
  if (category) confidence += 0.4;
  if (area) confidence += 0.2;
  if (dateIso) confidence += 0.1;
  if (text.length >= 18) confidence += 0.05;
  confidence = Math.min(0.95, Number(confidence.toFixed(2)));

  const catLabel = category
    ? CATEGORY_LABELS[category]?.[urdu ? 'ur' : 'en'] || category
    : urdu
      ? 'کاریگر'
      : 'Kaarigar';

  const replyText =
    confidence < 0.55 || (!category && !area)
      ? urdu
        ? 'معذرت، مجھے پوری بات سمجھ نہیں آئی۔ آپ کون سی سروس چاہتے ہیں؟ الیکٹریشن، پلمبر، اے سی، کارپینٹر، مکینک یا پینٹر؟'
        : 'I was not completely sure what you need. Which service would you like — Electrician, Plumber, AC Tech, Carpenter, Mechanic, or Painter?'
      : urdu
        ? `جی بالکل! ${area ? `${area} میں ` : ''}${catLabel} کی تفصیلات تیار ہیں۔`
        : `Got it! Looking for a verified ${catLabel}${area ? ` in ${area}` : ''}.`;

  return {
    parsed: {
      category,
      area,
      date: dateIso,
      description: text.length >= 6 ? text : null,
      confidence,
      replyText,
    },
    source: 'fallback',
  };
}

module.exports = {
  CATEGORY_LABELS,
  STATUS_LABELS_UR,
  KNOWN_AREAS,
  shouldRespondInUrdu,
  isAmbiguousHomeMechanic,
  detectCategoryFromTranscript,
  extractAreaFromText,
  extractCityFromText,
  extractComplexityFromText,
  extractDateFromText,
  normalizeDate,
  formatDateFriendly,
  detectSymptomPhrase,
  isAffirmative,
  isNegative,
  classifyIntent,
  fallbackParseTranscript,
};
