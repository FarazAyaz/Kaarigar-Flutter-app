const { ISSUE_RULES, estimateFairPrice } = require('./fairPrice');
const { buildRuleBasedDiagnosis } = require('./diagnosisEngine');

const ABUSIVE_PATTERNS = [
  /\b(idiot|stupid|scammer|fraud|thief|chor|harami|kutta|pagal|bakwas|beghairat|lanat|bewaqoof)\b/i,
  /(چور|کمینہ|بکواس|بیوقوف|لعنت|حرامی)/,
];

const PHRASE_MAP = [
  [/on my way/i, 'میں راستے میں ہوں'],
  [/i will reach in (\d+) minutes?/i, (_, m) => `میں ${m} منٹ میں پہنچ جاؤں گا`],
  [/please share your address/i, 'براہ کرم اپنا پتہ بھیج دیں'],
  [/can you come today/i, 'کیا آپ آج آ سکتے ہیں؟'],
  [/what is the price/i, 'اس کی قیمت کتنی ہوگی؟'],
  [/ceiling fan/i, 'چھت کا پنکھا'],
  [/ac is not cooling/i, 'اے سی ٹھنڈا نہیں کر رہا'],
  [/water leak/i, 'پانی لیک ہو رہا ہے'],
  [/میں راستے میں ہوں/, 'I am on my way'],
  [/جی میں آ رہا ہوں/, 'Yes, I am coming'],
  [/10 منٹ میں پہنچ جاؤں گا/, 'I will reach in 10 minutes'],
  [/15 منٹ میں پہنچ جاؤں گا/, 'I will reach in 15 minutes'],
  [/20 منٹ میں پہنچ جاؤں گا/, 'I will reach in 20 minutes'],
  [/میں پہنچ گیا ہوں/, 'I have arrived'],
  [/آپ کا پتہ بھیج دیں/, 'Please share your address'],
  [/کام مکمل ہو گیا/, 'The job is completed'],
];

const KNOWN_AREAS = [
  'G-10',
  'G-11',
  'G-9',
  'F-8',
  'F-10',
  'I-8',
  'Saddar',
  'Satellite Town',
  'Bahria Town',
  'DHA',
];

function detectCategoryFromText(text = '') {
  for (const rule of ISSUE_RULES) {
    if (rule.pattern.test(text)) {
      return rule.category;
    }
  }
  const lower = text.toLowerCase();
  if (/ac|split|inverter|refrigerant|cooling/.test(lower)) return 'ac';
  if (/plumb|water|pipe|leak|tap|sink|geyser|drain/.test(lower)) return 'plumber';
  if (/carpenter|wood|door|hinge|lock|cabinet|furniture/.test(lower)) return 'carpenter';
  if (/mechanic|car|bike|engine|brake|tyre|battery/.test(lower)) return 'mechanic';
  if (/paint|wall|ceiling|distemper|polish|seepage/.test(lower)) return 'painter';
  return 'electrician';
}

function diagnose({
  text = '',
  answers = [],
  categoryHint = null,
  photoCount = 0,
  audioTranscript = '',
  locale = 'en',
}) {
  return buildRuleBasedDiagnosis({
    text,
    answers,
    categoryHint,
    photoCount,
    audioTranscript,
    locale,
  });
}

function transcribe({ hintText = '' } = {}) {
  const cleaned = (hintText || '').trim();
  if (cleaned) {
    return {
      transcript: cleaned,
      language: /[\u0600-\u06FF]/.test(cleaned) ? 'ur' : 'en',
      transcribed: true,
      requiresProviderKey: false,
      source: 'fallback',
    };
  }
  return {
    transcript: '',
    language: 'ur',
    transcribed: false,
    requiresProviderKey: true,
    message:
      'Server audio transcription requires GEMINI_API_KEY or OPENAI_API_KEY in kaarigar-api/.env. Use on-device speech recognition or type instead.',
    source: 'fallback',
  };
}

function translate({ text = '', from = 'auto', to = 'ur' }) {
  const clean = (text || '').trim();
  if (!clean) {
    return { translatedText: '', from, to, source: 'fallback' };
  }

  for (const [pattern, replacement] of PHRASE_MAP) {
    if (pattern.test(clean)) {
      const out =
        typeof replacement === 'function'
          ? clean.replace(pattern, replacement)
          : replacement;
      return { translatedText: out, from, to, source: 'fallback' };
    }
  }

  // Honest fallback: return null translatedText when we cannot reliably translate offline
  return {
    translatedText: null,
    from,
    to,
    source: 'fallback',
  };
}

const URDU_DIGIT_MAP = {
  '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
  '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
  '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
  '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
};

function normalizeDigits(text = '') {
  return String(text || '').replace(/[۰-۹٠-٩]/g, (ch) => URDU_DIGIT_MAP[ch] || ch);
}

const WORKER_CATEGORY_RULES = [
  {
    category: 'ac',
    pattern: /\b(ac|air\s*condition\w*|split\s*ac|inverter\s*ac|hvac|compressor|cooling|gas\s*refill|fridge\s*gas)\b|اے\s*سی|ایئر\s*کنڈیشنر/i,
  },
  {
    category: 'plumber',
    pattern: /\b(plumber|plumbing|pipe|leak|tap|faucet|water\s*motor|geyser|sanitary|drain|sink|nalka|paani|pani)\b|پلمبر|پائپ|نل|گیزر|پانی/i,
  },
  {
    category: 'electrician',
    pattern: /\b(electrician|electrical|wiring|ups|inverter|breaker|switchboard|switch|socket|fan|bijli|bijli\s*wala)\b|الیکٹریشن|بجلی|وائرنگ|یو\s*پی\s*ایس|پنکھا/i,
  },
  {
    category: 'carpenter',
    pattern: /\b(carpenter|carpentry|wood\w*|door|cabinet|cupboard|wardrobe|furniture|lock|hinge|lakri|darwaza)\b|کارپینٹر|بڑھئی|لکڑی|دروازہ|فرنیچر|الماری/i,
  },
  {
    category: 'mechanic',
    pattern: /\b(mechanic|car|bike|motorcycle|engine|brake|clutch|tyre|tire|puncture|battery|tuning|gaari|gadi)\b|مکینک|گاڑی|بائیک|انجن|بریک/i,
  },
  {
    category: 'painter',
    pattern: /\b(painter|paint|painting|wall|ceiling|distemper|emulsion|polish|whitewash|seepage|rang|deewar|diwar)\b|پینٹر|رنگ|پینٹ|دیوار|پالش/i,
  },
];

const SKILL_KEYWORDS = [
  { label: 'UPS Installation', pattern: /\bups\b|inverter\s*wiring|یو\s*پی\s*ایس/i },
  { label: 'House Wiring', pattern: /\bwiring\b|house\s*wiring|وائرنگ|تار/i },
  { label: 'Ceiling Fan Repair', pattern: /\bfan\b|ceiling\s*fan|پنکھا|پنکھے/i },
  { label: 'Circuit Breaker Repair', pattern: /\bbreaker\b|distribution\s*board|switchboard|بریکر|سوئچ/i },
  { label: 'LED Lighting', pattern: /\bled\b|light(?:s|ing)?|لائٹ/i },
  { label: 'Pipe Leak Repair', pattern: /\bpipe\b|\bleak(?:age|ing)?\b|پائپ|لیک/i },
  { label: 'Geyser Installation', pattern: /\bgeyser\b|گیزر/i },
  { label: 'Water Motor Repair', pattern: /\bwater\s*motor\b|\bmotor\b|موٹر/i },
  { label: 'Sanitary Fitting', pattern: /\bsanitary\b|\bbathroom\b|\btap\b|\bnalka\b|نل|باتھ\s*روم/i },
  { label: 'Drain Unclogging', pattern: /\bdrain\b|\bsink\b|گٹر|نالی/i },
  { label: 'Split AC Service', pattern: /\bsplit\s*ac\b|ac\s*service|ac\s*wash|سروس|اے\s*سی\s*سروس/i },
  { label: 'Inverter AC Gas Refill', pattern: /\bgas\s*(?:refill|charging|charge)\b|inverter\s*ac|گیس/i },
  { label: 'Compressor Repair', pattern: /\bcompressor\b|کمپریسر/i },
  { label: 'AC Installation', pattern: /\bac\s*(?:install|fitting)\b|انسٹالیشن|فٹنگ/i },
  { label: 'PCB Card Repair', pattern: /\bpcb\b|card\s*repair|کارڈ/i },
  { label: 'Door Fitting', pattern: /\bdoor\b|\bdarwaza\b|\block\b|\bhinge\b|دروازہ|تالا/i },
  { label: 'Custom Cabinets', pattern: /\bcabinet\b|\bkitchen\s*wood|\bwardrobe\b|\bcupboard\b|الماری|کچن/i },
  { label: 'Furniture Repair', pattern: /\bfurniture\b|\bbed\b|\bchair\b|\btable\b|فرنیچر/i },
  { label: 'Wood Polish', pattern: /\bwood\s*polish\b|\bpolish\b|پالش/i },
  { label: 'Car Battery & Jumpstart', pattern: /\bbattery\b|jumpstart|بیٹری/i },
  { label: 'Engine Diagnostics', pattern: /\bengine\b|tune[-\s]?up|tuning|انجن|ٹیوننگ/i },
  { label: 'Brake & Suspension', pattern: /\bbrake\b|\bsuspension\b|\bclutch\b|بریک|کلچ/i },
  { label: 'Bike Repair', pattern: /\bbike\b|\bmotorcycle\b|بائیک/i },
  { label: 'Interior Wall Painting', pattern: /\binterior\b|\bemulsion\b|\bdistemper\b|\bwall\s*paint|رنگ|ڈسٹمپر/i },
  { label: 'Weather Shield Exterior', pattern: /\bweather\s*shield\b|\bexterior\b|ویدر\s*شیلڈ/i },
  { label: 'Dampness Treatment', pattern: /\bseepage\b|\bdamp\b|نمی|سیپیج/i },
];

const AREA_CITY_PATTERNS = [
  { area: 'G-10', city: 'Islamabad', pattern: /\bg[-\s]?10\b|جی[\s-]?10/i },
  { area: 'G-11', city: 'Islamabad', pattern: /\bg[-\s]?11\b|جی[\s-]?11/i },
  { area: 'G-9', city: 'Islamabad', pattern: /\bg[-\s]?9\b|جی[\s-]?9/i },
  { area: 'F-8', city: 'Islamabad', pattern: /\bf[-\s]?8\b|ایف[\s-]?8/i },
  { area: 'F-10', city: 'Islamabad', pattern: /\bf[-\s]?10\b|ایف[\s-]?10/i },
  { area: 'I-8', city: 'Islamabad', pattern: /\bi[-\s]?8\b|آئی[\s-]?8/i },
  { area: 'Blue Area', city: 'Islamabad', pattern: /\bblue\s*area\b|بلو\s*ایریا/i },
  { area: 'Saddar', city: 'Rawalpindi', pattern: /\bsaddar\b|\bsadar\b|صدر/i },
  { area: 'Satellite Town', city: 'Rawalpindi', pattern: /\bsatellite(?:\s+town)?\b|سیٹلائٹ(?:\s+ٹاؤن)?/i },
  { area: 'Chaklala', city: 'Rawalpindi', pattern: /\bchaklala\b|چکلالہ/i },
  { area: 'Bahria Town', city: 'Rawalpindi', pattern: /\bbahria(?:\s+town)?\b|بحریہ(?:\s+ٹاؤن)?/i },
  { area: 'DHA', city: 'Islamabad', pattern: /\bdha\b|\bdefence\b|ڈی[\s-]?ایچ[\s-]?اے|ڈیفنس/i },
];

const DEFAULT_SKILLS_BY_CATEGORY = {
  electrician: ['House Wiring', 'Ceiling Fan Repair', 'UPS Installation'],
  plumber: ['Pipe Leak Repair', 'Sanitary Fitting', 'Geyser Installation'],
  ac: ['Split AC Service', 'Inverter AC Gas Refill', 'AC Installation'],
  carpenter: ['Door Fitting', 'Custom Cabinets', 'Furniture Repair'],
  mechanic: ['Engine Diagnostics', 'Car Battery & Jumpstart', 'Brake & Suspension'],
  painter: ['Interior Wall Painting', 'Dampness Treatment', 'Wood Polish'],
};

const DEFAULT_RATES_BY_CATEGORY = {
  electrician: 900,
  plumber: 800,
  ac: 1500,
  carpenter: 1000,
  mechanic: 1200,
  painter: 1500,
};

const CATEGORY_TITLES = {
  electrician: { en: 'Electrician', ur: 'الیکٹریشن' },
  plumber: { en: 'Plumber', ur: 'پلمبر' },
  ac: { en: 'AC Technician', ur: 'اے سی ٹیکنیشن' },
  carpenter: { en: 'Carpenter', ur: 'کارپینٹر' },
  mechanic: { en: 'Mechanic', ur: 'مکینک' },
  painter: { en: 'Painter', ur: 'پینٹر' },
};

const FOLLOW_UP_PROMPTS = {
  fullName: {
    field: 'fullName',
    questionEn: 'What is your full name?',
    questionUr: 'آپ کا پورا نام کیا ہے؟',
  },
  category: {
    field: 'category',
    questionEn:
      'What trade or service do you provide (Electrician, Plumber, AC Technician, Carpenter, Mechanic, or Painter)?',
    questionUr:
      'آپ کون سا کام کرتے ہیں؟ (الیکٹریشن، پلمبر، اے سی ٹیکنیشن، کارپینٹر، مکینک یا پینٹر)',
  },
  skills: {
    field: 'skills',
    questionEn: 'What specific skills or repairs do you specialize in (for example: UPS wiring, AC gas refill, or geyser repair)?',
    questionUr: 'آپ کو کن خاص کاموں میں مہارت ہے؟ (مثلاً یو پی ایس، وائرنگ، اے سی گیس یا گیزر مرمت)',
  },
  experienceYears: {
    field: 'experienceYears',
    questionEn: 'How many years of work experience do you have?',
    questionUr: 'آپ کو اس کام کا کتنے سال کا تجربہ ہے؟',
  },
  area: {
    field: 'area',
    questionEn: 'Which city and working area do you serve (for example: G-10 Islamabad or Saddar Rawalpindi)?',
    questionUr: 'آپ کس شہر اور علاقے میں کام کرتے ہیں؟ (مثلاً G-10 اسلام آباد یا صدر راولپنڈی)',
  },
  workingHours: {
    field: 'workingHours',
    questionEn: 'What are your available working hours (for example: 9 AM to 6 PM)?',
    questionUr: 'آپ کے کام کے اوقات کیا ہیں؟ (مثلاً صبح 9 بجے سے شام 6 بجے تک)',
  },
};

function formatClockHour(rawHour, periodHint = '') {
  let h = Number.parseInt(rawHour, 10);
  if (Number.isNaN(h) || h < 0 || h > 23) return null;
  const p = periodHint.toLowerCase();
  if (p === 'pm' || /shaam|sham|raat|evening|night|شام|رات/.test(p)) {
    if (h < 12) h += 12;
  } else if (p === 'am' || /subah|morning|صبح/.test(p)) {
    if (h === 12) h = 0;
  }
  const suffix = h >= 12 ? 'PM' : 'AM';
  const h12 = h % 12 === 0 ? 12 : h % 12;
  return `${h12}:00 ${suffix}`;
}

function extractWorkingHours(text = '') {
  const clean = normalizeDigits(text);
  if (/\b24\s*\/\s*7\b|\b24\s*(?:hours?|hrs?|ghante|ghanty)\b|24\s*گھنٹے|چوبیس\s*گھنٹے/i.test(clean)) {
    return '24/7 Available';
  }

  // English / mixed range: "9 am to 6 pm", "9am - 7pm", "8:00 AM to 5:00 PM"
  const amPmRange = clean.match(
    /\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\s*(?:to|se|-|–|تا|سے)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b/i
  );
  if (amPmRange) {
    const startH = Number.parseInt(amPmRange[1], 10);
    const startM = amPmRange[2] || '00';
    const startP = amPmRange[3].toUpperCase();
    const endH = Number.parseInt(amPmRange[4], 10);
    const endM = amPmRange[5] || '00';
    const endP = amPmRange[6].toUpperCase();
    if (startH >= 1 && startH <= 12 && endH >= 1 && endH <= 12) {
      return `${startH}:${startM} ${startP} - ${endH}:${endM} ${endP}`;
    }
  }

  // Roman Urdu / Urdu range: "subah 9 se shaam 6 baje" or "صبح 9 سے شام 6 بجے"
  const urduRange = clean.match(
    /(subah|morning|صبح)?\s*(\d{1,2})\s*(?:baje|bje|بجے)?\s*(?:se|to|-|سے|تا)\s*(shaam|sham|raat|evening|night|شام|رات)?\s*(\d{1,2})\s*(?:baje|bje|بجے)?/i
  );
  if (urduRange && (urduRange[1] || urduRange[3] || /baje|bje|بجے|hours?|timing|waqt|اوقات/i.test(clean))) {
    const start = formatClockHour(urduRange[2], urduRange[1] || 'am');
    const end = formatClockHour(urduRange[4], urduRange[3] || 'pm');
    if (start && end) return `${start} - ${end}`;
  }

  if (/subah\s*(?:se|to)\s*shaam|morning\s*(?:to|-)\s*evening|صبح\s*سے\s*شام/i.test(clean)) {
    return '9:00 AM - 6:00 PM';
  }
  if (/full\s*day|poora\s*din|پورا\s*دن/i.test(clean)) {
    return '9:00 AM - 8:00 PM';
  }
  return null;
}

function extractFullName(text = '') {
  const stopWords =
    /\b(hai|hain|hoon|hun|hu|from|and|aur|electrician|plumber|ac|carpenter|mechanic|painter|technician|kaam|saal|years?|islamabad|rawalpindi|mein|main|se)\b|ہے|ہوں|اور|سے|الیکٹریشن|پلمبر|مکینک|کارپینٹر|پینٹر/i;

  const patterns = [
    /(?:mera\s+naam|mera\s+nam|my\s+name\s+is|i\s+am\s+called|full\s+name\s+is)\s+([A-Za-z\u0600-\u06FF]+(?:\s+[A-Za-z\u0600-\u06FF]+){0,2})/i,
    /(?:میرا\s+نام|نام)\s+([\u0600-\u06FF]+(?:\s+[\u0600-\u06FF]+){0,2})/,
    /(?:^|[.,\n]\s*)(?:i\s+am|i'm)\s+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)?)/,
  ];

  for (const regex of patterns) {
    const match = text.match(regex);
    if (!match || !match[1]) continue;
    const words = match[1]
      .trim()
      .split(/\s+/)
      .filter((w) => w.length >= 2 && !stopWords.test(w));
    if (words.length > 0) {
      return words.slice(0, 3).join(' ');
    }
  }
  return null;
}

function buildMissingFieldsAndFollowUps(profile) {
  const missingFields = [];
  if (!profile.fullName) missingFields.push('fullName');
  if (!profile.category) missingFields.push('category');
  if (!profile.skillsExtracted || !profile.skills || profile.skills.length === 0) {
    missingFields.push('skills');
  }
  if (profile.experienceYears === null || profile.experienceYears === undefined) {
    missingFields.push('experienceYears');
  }
  if (!profile.area) missingFields.push('area');
  if (!profile.workingHours) missingFields.push('workingHours');

  const followUpQuestions = missingFields
    .map((field) => FOLLOW_UP_PROMPTS[field])
    .filter(Boolean);

  return {
    missingFields,
    followUpQuestions,
    followUpQuestionEn: followUpQuestions[0]?.questionEn || null,
    followUpQuestionUr: followUpQuestions[0]?.questionUr || null,
    isComplete: missingFields.length === 0,
  };
}

function extractWorkerProfile({ transcript = '', answers = [] }) {
  const rawJoined = [transcript, ...(Array.isArray(answers) ? answers : [])]
    .filter(Boolean)
    .join('. ')
    .trim();
  const joined = normalizeDigits(rawJoined);

  // 1. Profession / service category (null if not mentioned, never blindly guessed)
  let category = null;
  for (const rule of WORKER_CATEGORY_RULES) {
    if (rule.pattern.test(joined)) {
      category = rule.category;
      break;
    }
  }

  // 2. Full name
  const fullName = extractFullName(rawJoined);

  // 3. Years of experience (null if not mentioned)
  let experienceYears = null;
  const expMatch = joined.match(/(\d{1,2})\s*(?:\+\s*)?(?:years?|yrs?|saal|sal|سال)/i);
  if (expMatch) {
    experienceYears = Math.max(0, Math.min(50, Number.parseInt(expMatch[1], 10)));
  }

  // 4. City and working area
  let area = null;
  let city = null;
  if (/\brawalpindi\b|\bpindi\b|راولپنڈی|پنڈی/i.test(joined)) {
    city = 'Rawalpindi';
  } else if (/\bislamabad\b|\bisb\b|اسلام\s*آباد/i.test(joined)) {
    city = 'Islamabad';
  }

  for (const entry of AREA_CITY_PATTERNS) {
    if (entry.pattern.test(joined)) {
      area = entry.area;
      if (!city) city = entry.city;
      break;
    }
  }
  if (!area) {
    const sectorMatch = joined.match(/\b([efghi])[-\s]?(\d{1,2})\b/i);
    if (sectorMatch) {
      area = `${sectorMatch[1].toUpperCase()}-${sectorMatch[2]}`;
      if (!city) city = 'Islamabad';
    }
  }

  // 5. Skills explicitly mentioned in Urdu / Roman Urdu / English
  const detectedSkills = [];
  for (const sk of SKILL_KEYWORDS) {
    if (sk.pattern.test(joined) && !detectedSkills.includes(sk.label)) {
      detectedSkills.push(sk.label);
    }
  }
  const skillsExtracted = detectedSkills.length > 0;
  const suggestedSkills = category
    ? DEFAULT_SKILLS_BY_CATEGORY[category] || ['General Repair']
    : ['General Repair'];
  const skills = skillsExtracted ? detectedSkills.slice(0, 8) : [];

  // 6. Working hours
  const workingHours = extractWorkingHours(joined);

  // 7. Starting rate (optional PKR extraction)
  let rate = category ? DEFAULT_RATES_BY_CATEGORY[category] || 1000 : 1000;
  const rateMatch =
    joined.match(/(?:rs\.?|pkr|rupay|rupees|rate)\s*(\d{3,5})/i) ||
    joined.match(/(\d{3,5})\s*(?:rs\.?|pkr|rupay|rupees|روپے)/i);
  if (rateMatch) {
    const parsedRate = Number.parseInt(rateMatch[1], 10);
    if (parsedRate >= 200 && parsedRate <= 100000) {
      rate = parsedRate;
    }
  }

  // 8. Short professional description (bilingual)
  const catEn = category ? CATEGORY_TITLES[category]?.en || category : 'Home Service Technician';
  const catUr = category ? CATEGORY_TITLES[category]?.ur || category : 'کاریگر';
  const locationEn = [area, city].filter(Boolean).join(', ') || 'Islamabad & Rawalpindi';
  const locationUr = [area, city].filter(Boolean).join('، ') || 'اسلام آباد اور راولپنڈی';
  const expEn = experienceYears !== null ? ` with ${experienceYears} years of experience` : '';
  const expUr = experienceYears !== null ? ` (${experienceYears} سال کا تجربہ)` : '';
  const skillsEn = skills.length > 0 ? ` Specializing in ${skills.slice(0, 3).join(', ')}.` : '';
  const hoursEn = workingHours ? ` Available ${workingHours}.` : '';
  const hoursUr = workingHours ? ` اوقاتِ کار: ${workingHours}۔` : '';

  const bioEn = `${fullName ? `${fullName} is a` : 'Experienced'} ${catEn}${expEn} serving ${locationEn}.${skillsEn}${hoursEn}`.trim();
  const bioUr = `${fullName ? `${fullName} — ` : ''}${locationUr} میں ماہر ${catUr}${expUr}۔${hoursUr}`.trim();

  const followUps = buildMissingFieldsAndFollowUps({
    fullName,
    category,
    skills,
    skillsExtracted,
    experienceYears,
    area,
    workingHours,
  });

  return {
    fullName: fullName || null,
    name: fullName || null,
    category,
    experienceYears,
    city: city || (area ? 'Islamabad' : null),
    area,
    workingHours,
    rate,
    skills,
    suggestedSkills,
    bioEn,
    bioUr,
    ...followUps,
    source: 'fallback',
    usedFallback: true,
    fallbackNoticeEn:
      'Extracted using Kaarigar rule-based fallback (no live AI API key configured). Please review and edit your details before saving.',
    fallbackNoticeUr:
      'یہ تفصیلات آف لائن/رول بیسڈ سسٹم سے نکالی گئی ہیں (لائیو AI کلید سیٹ نہیں ہے)۔ محفوظ کرنے سے پہلے براہ کرم چیک اور درست کر لیں۔',
  };
}

function summarizeReviews({ workerName, category, reviews = [] }) {
  if (!reviews.length) {
    return {
      summary: `${workerName || 'This worker'} is a verified ${category} ready for bookings on Kaarigar.`,
      highlights: ['Verified profile', 'Upfront pricing'],
      source: 'fallback',
    };
  }

  const avg =
    reviews.reduce((sum, r) => sum + (Number(r.rating) || 0), 0) / reviews.length;
  const tagCounts = new Map();
  for (const r of reviews) {
    for (const tag of r.tags || []) {
      tagCounts.set(tag, (tagCounts.get(tag) || 0) + 1);
    }
  }
  const topTags = [...tagCounts.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 4)
    .map(([t, c]) => `${t} (${c})`);

  const summary =
    avg >= 4.5
      ? `Customers consistently praise ${workerName || 'this worker'} (${avg.toFixed(1)}★ across ${reviews.length} reviews) for punctual arrival, neat ${category} work, and transparent pricing.`
      : `Rated ${avg.toFixed(1)}★ across ${reviews.length} completed ${category} jobs on Kaarigar with verified customer feedback.`;

  return {
    summary,
    highlights: topTags.length ? topTags : ['Verified jobs', 'Direct cash after work'],
    source: 'fallback',
  };
}

function workerJobLine({ category, jobsCompleted = 0, area, skills = [] }) {
  const topSkill = skills[0] || `${category} jobs`;
  if (jobsCompleted >= 20) {
    return {
      line: `Completed ${jobsCompleted} verified ${category} jobs near ${area || 'Islamabad'}`,
      source: 'fallback',
    };
  }
  if (jobsCompleted > 0) {
    return {
      line: `Specialist in ${topSkill} • ${jobsCompleted} completed jobs`,
      source: 'fallback',
    };
  }
  return {
    line: `Verified ${category} specialist serving ${area || 'Islamabad & Rawalpindi'}`,
    source: 'fallback',
  };
}

function analyzeReview({ comment = '', rating = 5, voiceTranscript = '', recentBurstCount = 0 }) {
  const text = `${comment || ''} ${voiceTranscript || ''}`.trim();
  const flags = [];

  if (ABUSIVE_PATTERNS.some((p) => p.test(text))) {
    flags.push({
      type: 'abusive_voice',
      severity: 'high',
      reason: 'Abusive or insulting language detected in review text/transcript.',
    });
  }

  if (recentBurstCount >= 3) {
    flags.push({
      type: 'fake_review',
      severity: 'high',
      reason: `${recentBurstCount} rapid reviews submitted from the same account within 15 minutes.`,
    });
  } else if (
    rating === 5 &&
    /^(best|nice|good|awesome|5 stars|great)!*$/i.test((comment || '').trim())
  ) {
    flags.push({
      type: 'fake_review',
      severity: 'low',
      reason: 'Generic one-word five-star review flagged for quality check.',
    });
  }

  let sentiment = 'neutral';
  if (rating >= 4) sentiment = 'positive';
  else if (rating <= 2) sentiment = 'negative';

  return {
    sentiment,
    flags,
    source: 'fallback',
  };
}

module.exports = {
  diagnose,
  transcribe,
  translate,
  extractWorkerProfile,
  buildMissingFieldsAndFollowUps,
  summarizeReviews,
  workerJobLine,
  analyzeReview,
  detectCategoryFromText,
};
