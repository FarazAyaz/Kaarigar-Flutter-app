const { ISSUE_RULES, estimateFairPrice } = require('./fairPrice');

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

function diagnose({ text = '', photoCount = 0, audioTranscript = '', locale = 'en' }) {
  const combined = [text, audioTranscript].filter(Boolean).join(' ').trim();
  const category = detectCategoryFromText(combined);
  const est = estimateFairPrice(category, combined);

  let confidence = 0.62;
  if (combined.length >= 12) confidence += 0.14;
  if (photoCount > 0) confidence += 0.08;
  confidence = Math.min(0.89, Number(confidence.toFixed(2)));

  const urduSummaryMap = {
    electrician: 'بجلی یا پنکھے کی خرابی کا امکان ہے — تصدیق شدہ الیکٹریشن سے معائنہ کروائیں۔',
    plumber: 'پانی کے پائپ یا نلکے میں لیکج ہے — پلمبر موقع پر درست کر دے گا۔',
    ac: 'اے سی کی گیس کم یا فلٹر بند ہو سکتا ہے — اے سی ٹیکنیشن درکار ہے۔',
    carpenter: 'دروازے، قبضے یا لکڑی کے کام کی مرمت درکار ہے۔',
    mechanic: 'گاڑی یا بائیک کی بیٹری یا انجن چیک کروانے کی ضرورت ہے۔',
    painter: 'دیوار کی مرمت اور رنگ و روغن کے لیے پینٹر درکار ہے۔',
  };

  return {
    issueTitle: est.title,
    explanation: locale.startsWith('ur') ? urduSummaryMap[category] : est.explanation,
    urduBrief: urduSummaryMap[category],
    confidence,
    category,
    urgencySuggestion: est.urgencySuggestion,
    priceMin: est.priceMin,
    priceMax: est.priceMax,
    currency: 'PKR',
    source: 'fallback',
  };
}

function transcribe({ hintText = '' } = {}) {
  const cleaned = (hintText || '').trim();
  return {
    transcript:
      cleaned ||
      'Voice note uploaded (automatic speech transcription requires GEMINI_API_KEY).',
    language: /[\u0600-\u06FF]/.test(cleaned) ? 'ur' : 'en',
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

function extractWorkerProfile({ transcript = '', answers = [] }) {
  const joined = [transcript, ...(Array.isArray(answers) ? answers : [])]
    .filter(Boolean)
    .join('. ')
    .trim();

  const category = detectCategoryFromText(joined);

  // Name extraction ("Mera naam X hai" or "My name is X")
  let name = null;
  const nameMatch =
    joined.match(/(?:mera naam|my name is|i am|نام)\s+([A-Za-z\u0600-\u06FF]+(?:\s+[A-Za-z\u0600-\u06FF]+)?)/i);
  if (nameMatch) {
    name = nameMatch[1].replace(/\b(hai|hoon|hu|from|and)\b/gi, '').trim();
  }

  // Experience years extraction ("7 saal", "10 years")
  let experienceYears = 3;
  const expMatch = joined.match(/(\d{1,2})\s*(?:years?|yrs?|saal|sal|سال)/i);
  if (expMatch) {
    experienceYears = Math.max(0, Math.min(45, Number.parseInt(expMatch[1], 10)));
  }

  // Area extraction
  let area = 'G-10';
  for (const candidate of KNOWN_AREAS) {
    if (joined.toLowerCase().includes(candidate.toLowerCase())) {
      area = candidate;
      break;
    }
  }
  const sectorMatch = joined.match(/\b([efghi])[-\s]?(\d{1,2})\b/i);
  if (sectorMatch) {
    area = `${sectorMatch[1].toUpperCase()}-${sectorMatch[2]}`;
  }

  const defaultSkills = {
    electrician: ['House Wiring', 'Ceiling Fan Repair', 'UPS Installation'],
    plumber: ['Pipe Leak Repair', 'Tap & Sanitary Fitting', 'Geyser Service'],
    ac: ['Split AC Service', 'Inverter Gas Refill', 'Water Leak Fix'],
    carpenter: ['Door & Lock Repair', 'Cabinet Hinges', 'Wood Polish'],
    mechanic: ['Engine Tune-up', 'Battery & Starter', 'Brake Service'],
    painter: ['Interior Emulsion', 'Seepage Treatment', 'Door Polish'],
  };

  const defaultRates = {
    electrician: 900,
    plumber: 800,
    ac: 1500,
    carpenter: 1000,
    mechanic: 1200,
    painter: 1500,
  };

  return {
    name: name || null,
    category,
    experienceYears,
    area,
    rate: defaultRates[category] || 1000,
    skills: defaultSkills[category] || ['General Repair'],
    bioEn: `Experienced ${category} with ${experienceYears} years serving ${area} and nearby areas.`,
    bioUr: `${area} اور قریبی علاقوں میں ${experienceYears} سال کے تجربے کے ساتھ ماہر کاریگر۔`,
    source: 'fallback',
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
  summarizeReviews,
  workerJobLine,
  analyzeReview,
  detectCategoryFromText,
};
