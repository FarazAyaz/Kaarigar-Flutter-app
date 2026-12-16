const prisma = require('../../utils/prisma');

/**
 * Kaarigar AI Fair Price Estimation Service.
 *
 * Design principles:
 * 1. Inspect real PostgreSQL data first (worker_profiles.rate and completed
 *    bookings' agreedPrice / cashReceived).
 * 2. Fall back transparently to clearly marked configurable baselines only when
 *    database history is insufficient — never fabricate "verified market rates".
 * 3. Keep every PKR calculation simple, deterministic, and explainable on the
 *    server (works without external API keys).
 * 4. Ask simple follow-up questions when key pricing inputs (scope, city/area,
 *    or complexity) are missing, and refuse to fabricate a range when info is
 *    insufficient.
 * 5. Never set or lock a final booking price or modify worker rates.
 */

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const VALID_COMPLEXITIES = ['simple', 'standard', 'complex'];

// Clearly identified configurable baselines (PKR) used ONLY when DB history is
// insufficient for a category/area. Can be overridden via environment variables.
const CONFIGURABLE_BASELINES = {
  electrician: {
    laborBase: Number(process.env.PRICE_BASE_ELECTRICIAN) || 1000,
    labelEn: 'Electrician',
    labelUr: 'الیکٹریشن',
  },
  plumber: {
    laborBase: Number(process.env.PRICE_BASE_PLUMBER) || 900,
    labelEn: 'Plumber',
    labelUr: 'پلمبر',
  },
  ac: {
    laborBase: Number(process.env.PRICE_BASE_AC) || 1600,
    labelEn: 'AC Technician',
    labelUr: 'اے سی ٹیکنیشن',
  },
  carpenter: {
    laborBase: Number(process.env.PRICE_BASE_CARPENTER) || 1200,
    labelEn: 'Carpenter',
    labelUr: 'کارپینٹر',
  },
  mechanic: {
    laborBase: Number(process.env.PRICE_BASE_MECHANIC) || 1100,
    labelEn: 'Mechanic',
    labelUr: 'مکینک',
  },
  painter: {
    laborBase: Number(process.env.PRICE_BASE_PAINTER) || 1800,
    labelEn: 'Painter',
    labelUr: 'پینٹر',
  },
};

// Simple, transparent complexity multipliers applied to base labor rate
const COMPLEXITY_MULTIPLIERS = {
  simple: { min: 0.85, max: 1.15, labelEn: 'Simple / Minor', labelUr: 'آسان / معمولی' },
  standard: { min: 1.0, max: 1.4, labelEn: 'Standard Repair', labelUr: 'عام مرمت' },
  complex: { min: 1.45, max: 2.15, labelEn: 'Complex / Major', labelUr: 'پیچیدہ / بڑا کام' },
};

// Material/parts rules — material cost is ONLY included when the customer's
// problem/diagnosis clearly mentions parts or consumables.
const MATERIAL_RULES = [
  {
    category: 'ac',
    pattern: /(gas|refrigerant|refill|leak|coil|capacitor|pcb|compressor|گیس|کیپیسٹر|کمپریسر)/i,
    min: 1200,
    max: 2800,
    noteEn: 'Possible refrigerant gas refill, capacitor, or AC spare parts (depends on tonnage and fault).',
    noteUr: 'ممکنہ اے سی گیس ریفل، کیپیسٹر یا پرزہ جات (ٹن اور خرابی کے مطابق)۔',
  },
  {
    category: 'electrician',
    pattern: /(capacitor|breaker|socket|switch|wire|wiring|board|ups|battery|cable|بریکر|سوئچ|تار|کیپیسٹر|وائرنگ)/i,
    min: 300,
    max: 1400,
    noteEn: 'Possible capacitor, breaker, switch/socket, or wiring consumables.',
    noteUr: 'ممکنہ کیپیسٹر، بریکر، سوئچ یا وائرنگ کا سامان۔',
  },
  {
    category: 'plumber',
    pattern: /(pipe|tap|nalka|valve|washer|mixer|geyser|thermostat|seal|elbow|پائپ|نل|واشر|گیزر|والو)/i,
    min: 250,
    max: 1200,
    noteEn: 'Possible tap cartridge/washer, PPR/PVC pipe fittings, Teflon tape, or valve replacement.',
    noteUr: 'ممکنہ واشر، پائپ فٹنگ، والو یا نلکے کے پرزے۔',
  },
  {
    category: 'carpenter',
    pattern: /(lock|hinge|handle|channel|drawer|plywood|sheet|latch|تالا|قبضہ|ہینڈل|چینل|لکڑی)/i,
    min: 400,
    max: 1800,
    noteEn: 'Possible lock cylinder, heavy hinges, drawer channels, screws, or wood glue.',
    noteUr: 'ممکنہ تالا، قبضے، دراز چینل یا پیچ و ہارڈویئر۔',
  },
  {
    category: 'mechanic',
    pattern: /(brake|pad|battery|oil|filter|spark\s*plug|clutch|belt|coolant|tube|بریک|بیٹری|آئل|فلٹر|پلگ|کلچ)/i,
    min: 600,
    max: 3000,
    noteEn: 'Possible brake pads, spark plugs, oil/filters, or replacement auto parts (brand-dependent).',
    noteUr: 'ممکنہ بریک پیڈ، پلگ، آئل/فلٹر یا گاڑی کے پرزے (برانڈ کے مطابق)۔',
  },
  {
    category: 'painter',
    pattern: /(paint|putty|primer|emulsion|distemper|seepage|plaster|wall|room|polish|پینٹ|رنگ|پٹی|پرائمر|پلاسٹر|دیوار)/i,
    min: 1200,
    max: 4000,
    noteEn: 'Possible wall putty, primer, and paint gallon/bucket (depends on wall area and brand).',
    noteUr: 'ممکنہ پٹی، پرائمر اور پینٹ (دیوار کے رقبے اور برانڈ کے مطابق)۔',
  },
];

// Modest, transparent travel/area adjustment for outer twin-city zones
const OUTER_AREA_PATTERN = /(bahria|dha|gulberg|b-17|d-12|chak\s*shahzad|bahria\s*enclave|بحریہ|ڈی\s*ایچ\s*اے)/i;
const CENTRAL_AREA_PATTERN = /(g-6|g-7|g-8|g-9|g-10|g-11|f-6|f-7|f-8|f-10|f-11|i-8|i-9|i-10|e-11|saddar|satellite\s*town|chaklala|commercial\s*market|صدر|سیٹلائٹ)/i;

const COMPLEX_KEYWORDS =
  /(replace\w*|install\w*|full\s*house|whole\s*room|multiple|compressor|pcb|rewir\w*|concealed|underground|engine\s*overhaul|major|complete\s*paint|تبدیل|نیا\s*لگانا|مکمل|کمپریسر|پورا\s*کمرہ)/i;
const SIMPLE_KEYWORDS =
  /(check\w*|inspect\w*|minor|small|single|one\s*tap|one\s*switch|tighten|adjust|wash|clean|service\s*only|معمولی|صرف\s*چیک|چھوٹا|ایک\s*نل|صفائی)/i;
const CONCRETE_WORK_KEYWORDS =
  /(ac|cool|gas|filter|fan|pankha|breaker|trip|switch|socket|light|ups|wiring|pipe|leak|tap|nalka|sink|drain|geyser|motor|door|darwaza|lock|hinge|cabinet|furniture|car|bike|battery|brake|engine|puncture|oil|paint|wall|plaster|seepage|damp|اے\s*سی|پائپ|پانی|بجلی|پنکھا|دروازہ|تالا|گاڑی|بائیک|پینٹ|دیوار)/i;

const DISCLAIMER_EN =
  'Preliminary estimate only — this is NOT a confirmed worker quotation or guaranteed market price. Actual cost may change after the technician inspects the job on site.';
const DISCLAIMER_UR =
  'یہ صرف ابتدائی اندازہ ہے — یہ کاریگر کی حتمی قیمت یا مقررہ مارکیٹ ریٹ نہیں۔ اصل لاگت کاریگر کے موقع پر معائنے کے بعد تبدیل ہو سکتی ہے۔';

function median(values) {
  const nums = values
    .map((n) => Number(n))
    .filter((n) => Number.isFinite(n) && n > 0)
    .sort((a, b) => a - b);
  if (nums.length === 0) return null;
  const mid = Math.floor(nums.length / 2);
  return nums.length % 2 === 1
    ? nums[mid]
    : Math.round((nums[mid - 1] + nums[mid]) / 2);
}

function roundPkr(amount) {
  return Math.max(100, Math.round(Number(amount) / 50) * 50);
}

function formatPkr(amount) {
  return Number(amount).toLocaleString('en-US');
}

function detectComplexity(explicitComplexity, combinedText) {
  if (explicitComplexity && VALID_COMPLEXITIES.includes(explicitComplexity)) {
    return { value: explicitComplexity, inferred: false };
  }
  if (COMPLEX_KEYWORDS.test(combinedText)) {
    return { value: 'complex', inferred: true };
  }
  if (SIMPLE_KEYWORDS.test(combinedText)) {
    return { value: 'simple', inferred: true };
  }
  return { value: 'standard', inferred: true };
}

function detectMaterialsProvided(explicitFlag, answersText) {
  if (typeof explicitFlag === 'boolean') return explicitFlag;
  if (/(have\s*(?:my\s*own\s*)?(?:parts|material)|parts\s*already|samaan\s*(?:mere\s*paas|hai)|سامان\s*موجود)/i.test(answersText)) {
    return true;
  }
  return false;
}

function resolveAreaFactor(city, area) {
  const locText = `${city || ''} ${area || ''}`.trim();
  if (!locText) {
    return {
      factor: 1.0,
      hasLocation: false,
      noteEn: null,
      noteUr: null,
    };
  }
  if (OUTER_AREA_PATTERN.test(locText)) {
    return {
      factor: 1.08,
      hasLocation: true,
      noteEn: `Includes a modest travel allowance (~8%) for outer sectors/societies (${area || city}).`,
      noteUr: `دور دراز علاقے (${area || city}) کے لیے معمولی سفری الاؤنس (~8%) شامل ہے۔`,
    };
  }
  if (CENTRAL_AREA_PATTERN.test(locText)) {
    return {
      factor: 1.0,
      hasLocation: true,
      noteEn: `Adjusted for standard twin-city coverage in ${area || city}.`,
      noteUr: `${area || city} کے عام سروس ریٹ کے مطابق اندازہ لگایا گیا ہے۔`,
    };
  }
  return {
    factor: 1.05,
    hasLocation: true,
    noteEn: `Location "${area || city}" has limited local booking history; a small travel variance (~5%) is included.`,
    noteUr: `"${area || city}" کے لیے مقامی ریکارڈ کم ہے، اس لیے معمولی سفری فرق (~5%) شامل کیا گیا ہے۔`,
  };
}

/**
 * Queries real PostgreSQL pricing signals for a category (worker rates &
 * completed booking prices). Never throws on missing optional filters.
 */
async function fetchDatabasePricingStats({ category, city = '', area = '' }) {
  const [workers, completedBookings] = await Promise.all([
    prisma.workerProfile.findMany({
      where: { category, isSuspended: false },
      select: { rate: true, city: true, area: true, isVerified: true },
    }),
    prisma.booking.findMany({
      where: { category, status: 'completed' },
      select: { agreedPrice: true, cashReceived: true, address: true },
      orderBy: { completedAt: 'desc' },
      take: 50,
    }),
  ]);

  const verifiedWorkers = workers.filter((w) => w.isVerified && w.rate > 0);
  const ratePool = verifiedWorkers.length > 0
    ? verifiedWorkers
    : workers.filter((w) => w.rate > 0);

  const areaLower = String(area || '').trim().toLowerCase();
  const cityLower = String(city || '').trim().toLowerCase();

  const areaWorkers = areaLower
    ? ratePool.filter((w) => (w.area || '').toLowerCase().includes(areaLower))
    : [];
  const cityWorkers = cityLower
    ? ratePool.filter((w) => (w.city || '').toLowerCase().includes(cityLower))
    : [];

  const completedPrices = completedBookings
    .map((b) => b.cashReceived || b.agreedPrice)
    .filter((v) => Number.isFinite(v) && v > 0);

  const areaBookingPrices = areaLower
    ? completedBookings
        .filter((b) => (b.address || '').toLowerCase().includes(areaLower))
        .map((b) => b.cashReceived || b.agreedPrice)
        .filter((v) => Number.isFinite(v) && v > 0)
    : [];

  return {
    workerRateCount: ratePool.length,
    verifiedWorkerCount: verifiedWorkers.length,
    areaWorkerCount: areaWorkers.length,
    cityWorkerCount: cityWorkers.length,
    workerRateMedian: median(ratePool.map((w) => w.rate)),
    areaWorkerRateMedian: median(areaWorkers.map((w) => w.rate)),
    cityWorkerRateMedian: median(cityWorkers.map((w) => w.rate)),
    workerRateMin: ratePool.length ? Math.min(...ratePool.map((w) => w.rate)) : null,
    workerRateMax: ratePool.length ? Math.max(...ratePool.map((w) => w.rate)) : null,
    completedBookingCount: completedPrices.length,
    areaBookingCount: areaBookingPrices.length,
    completedBookingMedian: median(completedPrices),
    areaBookingMedian: median(areaBookingPrices),
  };
}

/**
 * Pure, deterministic price estimation calculation (exported for direct unit
 * testing including zero-data / insufficient-data cases).
 */
function computePriceEstimate({
  category,
  problemDescription = '',
  diagnosisTitle = '',
  diagnosisSummary = '',
  city = '',
  area = '',
  complexity = null,
  materialsProvidedByCustomer = null,
  answers = [],
  locale = 'en',
  dbStats = null,
}) {
  const cleanCat = VALID_CATEGORIES.includes(category) ? category : null;
  const answerList = Array.isArray(answers)
    ? answers.map((a) => String(a || '').trim()).filter(Boolean)
    : [];
  const answersText = answerList.join('. ');
  const combinedText = [problemDescription, diagnosisTitle, diagnosisSummary, answersText]
    .filter(Boolean)
    .join('. ')
    .trim();

  const stats = dbStats || {
    workerRateCount: 0,
    verifiedWorkerCount: 0,
    areaWorkerCount: 0,
    cityWorkerCount: 0,
    workerRateMedian: null,
    areaWorkerRateMedian: null,
    cityWorkerRateMedian: null,
    workerRateMin: null,
    workerRateMax: null,
    completedBookingCount: 0,
    areaBookingCount: 0,
    completedBookingMedian: null,
    areaBookingMedian: null,
  };

  // 1. Check if we even have a valid category & enough problem detail to estimate
  const hasConcreteScope =
    combinedText.length >= 10 &&
    (CONCRETE_WORK_KEYWORDS.test(combinedText) ||
      Boolean(diagnosisTitle && diagnosisTitle.trim().length >= 5) ||
      combinedText.split(/\s+/).length >= 4);

  if (!cleanCat || !hasConcreteScope) {
    return {
      canEstimate: false,
      currency: 'PKR',
      category: cleanCat,
      city: city || null,
      area: area || null,
      complexity: null,
      minPrice: null,
      maxPrice: null,
      expectedRangeLabel: null,
      laborCost: null,
      materialCost: null,
      confidenceLevel: 'low',
      reliabilityNoticeEn:
        'Not enough job details yet to produce a reliable PKR estimate. Please answer the follow-up question below so we do not guess.',
      reliabilityNoticeUr:
        'قابل اعتماد اندازے کے لیے ابھی تفصیل کم ہے۔ براہ کرم نیچے دیے گئے سوال کا جواب دیں تاکہ غلط اندازہ نہ لگایا جائے۔',
      dataSummary: {
        dataSource: 'insufficient_input',
        workerRateCount: stats.workerRateCount,
        areaWorkerCount: stats.areaWorkerCount,
        completedBookingCount: stats.completedBookingCount,
        usesConfigurableBaseline: false,
      },
      assumptionsEn: [],
      assumptionsUr: [],
      priceFactorsEn: [],
      priceFactorsUr: [],
      needsFollowUp: true,
      followUpQuestions: [
        {
          field: 'problemDescription',
          questionEn:
            'What exact repair or installation is needed (for example: AC gas refill, leaking kitchen pipe, ceiling fan capacitor, or repainting one room)?',
          questionUr:
            'کون سا کام یا مرمت کروانی ہے؟ (مثال: اے سی گیس، لیک پائپ، پنکھے کا کیپیسٹر، یا ایک کمرے کا پینٹ)',
          quickAnswersEn: [
            'AC not cooling (check / gas)',
            'Leaking tap or pipe repair',
            'Breaker tripping / fan repair',
            'Door lock or hinge repair',
          ],
          quickAnswersUr: [
            'اے سی ٹھنڈا نہیں کر رہا',
            'نلکا یا پائپ لیک ہے',
            'بریکر یا پنکھے کی مرمت',
            'دروازے یا تالے کی مرمت',
          ],
        },
      ],
      disclaimerEn: DISCLAIMER_EN,
      disclaimerUr: DISCLAIMER_UR,
      usedAiEnhancement: false,
      locale: String(locale || 'en').toLowerCase().startsWith('ur') ? 'ur' : 'en',
    };
  }

  const baseline = CONFIGURABLE_BASELINES[cleanCat];
  const complexityInfo = detectComplexity(complexity, combinedText);
  const mult = COMPLEXITY_MULTIPLIERS[complexityInfo.value];
  const areaInfo = resolveAreaFactor(city, area);
  const customerSuppliesParts = detectMaterialsProvided(
    materialsProvidedByCustomer,
    answersText
  );

  // 2. Pick Labor Anchor from real DB data first, falling back honestly to configurable baseline
  let laborAnchor = baseline.laborBase;
  let dataSource = 'configurable_baseline';
  let usesConfigurableBaseline = true;

  if (stats.areaWorkerCount >= 2 && stats.areaWorkerRateMedian) {
    laborAnchor = stats.areaWorkerRateMedian;
    dataSource = 'database_area_worker_rates';
    usesConfigurableBaseline = false;
  } else if (stats.workerRateCount >= 1 && stats.workerRateMedian) {
    laborAnchor = stats.workerRateMedian;
    dataSource = 'database_worker_rates';
    usesConfigurableBaseline = false;
  }

  // Blend real completed booking prices when available (real historical anchor)
  const historyMedian =
    stats.areaBookingCount >= 2 && stats.areaBookingMedian
      ? stats.areaBookingMedian
      : stats.completedBookingCount >= 1 && stats.completedBookingMedian
        ? stats.completedBookingMedian
        : null;

  let effectiveLaborBase = laborAnchor;
  if (historyMedian && !usesConfigurableBaseline) {
    // Only blend completed booking totals into labor conservatively (capped so
    // parts-heavy historical bookings don't distort labor alone)
    const conservativeHistoryLabor = Math.min(historyMedian, Math.round(laborAnchor * 1.6));
    effectiveLaborBase = Math.round(laborAnchor * 0.65 + conservativeHistoryLabor * 0.35);
    dataSource = 'database_history_and_worker_rates';
  } else if (historyMedian && usesConfigurableBaseline) {
    effectiveLaborBase = Math.round(baseline.laborBase * 0.5 + historyMedian * 0.5);
    dataSource = 'database_history_and_baseline';
  }

  const laborMin = roundPkr(effectiveLaborBase * mult.min * areaInfo.factor);
  const laborMax = Math.max(
    laborMin + 200,
    roundPkr(effectiveLaborBase * mult.max * areaInfo.factor)
  );

  // 3. Material / Spare Parts Estimate — ONLY when supported by problem/diagnosis keywords
  const matchedMaterial = MATERIAL_RULES.find(
    (r) => r.category === cleanCat && r.pattern.test(combinedText)
  );

  let materialCost = null;
  if (matchedMaterial && !customerSuppliesParts) {
    const matScale =
      complexityInfo.value === 'complex'
        ? 1.35
        : complexityInfo.value === 'simple'
          ? 0.75
          : 1.0;
    const matMin = roundPkr(matchedMaterial.min * matScale);
    const matMax = Math.max(matMin + 200, roundPkr(matchedMaterial.max * matScale));
    materialCost = {
      min: matMin,
      max: matMax,
      noteEn: matchedMaterial.noteEn,
      noteUr: matchedMaterial.noteUr,
    };
  }

  // 4. Total Min / Max PKR range
  const minPrice = roundPkr(laborMin + (materialCost ? materialCost.min : 0));
  const maxPrice = Math.max(
    minPrice + 300,
    roundPkr(laborMax + (materialCost ? materialCost.max : 0))
  );

  // 5. Build simple follow-up questions if location or complexity wasn't provided
  const followUpQuestions = [];
  if (!areaInfo.hasLocation) {
    followUpQuestions.push({
      field: 'area',
      questionEn: 'Which city and area are you in (e.g. G-10 Islamabad, F-8, Bahria Town, Saddar Rawalpindi)?',
      questionUr: 'آپ کس شہر اور علاقے میں ہیں؟ (مثلاً G-10 اسلام آباد، F-8، بحریہ ٹاؤن، صدر راولپنڈی)',
      quickAnswersEn: ['G-10, Islamabad', 'F-8, Islamabad', 'Bahria Town', 'Saddar, Rawalpindi'],
      quickAnswersUr: ['G-10 اسلام آباد', 'F-8 اسلام آباد', 'بحریہ ٹاؤن', 'صدر راولپنڈی'],
    });
  }
  if (complexityInfo.inferred && answerList.length === 0) {
    followUpQuestions.push({
      field: 'complexity',
      questionEn: 'How big is the job, and do you already have any replacement parts/materials?',
      questionUr: 'کام کتنا بڑا ہے، اور کیا ضروری پرزے یا سامان آپ کے پاس پہلے سے موجود ہے؟',
      quickAnswersEn: [
        'Minor check / small repair',
        'Standard repair (technician brings parts)',
        'Major replacement / multi-unit job',
        'I already have the parts/materials',
      ],
      quickAnswersUr: [
        'معمولی چیک یا چھوٹی مرمت',
        'عام مرمت (سامان کاریگر لائے گا)',
        'بڑا کام یا مکمل تبدیلی',
        'سامان میرے پاس موجود ہے',
      ],
    });
  }

  // 6. Honest Confidence Level & Reliability Notice
  let confidenceLevel = 'low';
  if (
    !usesConfigurableBaseline &&
    stats.workerRateCount >= 2 &&
    stats.completedBookingCount >= 2 &&
    areaInfo.hasLocation &&
    !complexityInfo.inferred
  ) {
    confidenceLevel = 'high';
  } else if (!usesConfigurableBaseline && stats.workerRateCount >= 1) {
    confidenceLevel = 'medium';
  }

  const reliabilityNoticeEn = usesConfigurableBaseline
    ? `Low historical data for ${baseline.labelEn} in Kaarigar right now (${stats.workerRateCount} worker rates, ${stats.completedBookingCount} completed bookings). Estimate uses Kaarigar's configurable baseline and is NOT a verified market rate.`
    : stats.completedBookingCount > 0
      ? `Calculated from ${stats.workerRateCount} Kaarigar ${baseline.labelEn.toLowerCase()} rate(s) and ${stats.completedBookingCount} completed booking(s) in the database. Not a guaranteed market quote.`
      : `Calculated from ${stats.workerRateCount} Kaarigar ${baseline.labelEn.toLowerCase()} profile rate(s) plus configurable scope multipliers (no completed bookings yet for this category).`;

  const reliabilityNoticeUr = usesConfigurableBaseline
    ? `اس وقت Kaarigar ڈیٹا بیس میں ${baseline.labelUr} کا تاریخی ریکارڈ محدود ہے (${stats.workerRateCount} کاریگر ریٹ، ${stats.completedBookingCount} مکمل آرڈرز)۔ یہ اندازہ بنیادی ریٹ پر مبنی ہے، مصدقہ مارکیٹ ریٹ نہیں۔`
    : stats.completedBookingCount > 0
      ? `یہ اندازہ ڈیٹا بیس میں موجود ${stats.workerRateCount} ${baseline.labelUr} ریٹ اور ${stats.completedBookingCount} مکمل آرڈرز کی بنیاد پر لگایا گیا ہے۔ حتمی قیمت معائنے کے بعد طے ہوگی۔`
      : `یہ اندازہ ڈیٹا بیس میں موجود ${stats.workerRateCount} ${baseline.labelUr} پروفائل ریٹ اور کام کی نوعیت کی بنیاد پر ہے (اس کیٹیگری میں ابھی مکمل آرڈرز موجود نہیں)۔`;

  // 7. Assumptions & Price Variance Factors
  const assumptionsEn = [
    `Estimated for a ${mult.labelEn.toLowerCase()} ${baseline.labelEn.toLowerCase()} job.`,
    areaInfo.noteEn || 'Assumes standard Islamabad / Rawalpindi service distance (no specific area provided yet).',
    customerSuppliesParts
      ? 'Excludes spare parts/materials because you indicated you will provide them.'
      : materialCost
        ? 'Includes an approximate allowance for common replacement parts/materials.'
        : 'Covers inspection and labor only; spare parts or consumables are not included unless needed after inspection.',
  ];

  const assumptionsUr = [
    `یہ اندازہ ${baseline.labelUr} کے ${mult.labelUr} کام کے لیے ہے۔`,
    areaInfo.noteUr || 'اسلام آباد / راولپنڈی کے عام فاصلے کے مطابق اندازہ لگایا گیا ہے (مخصوص علاقہ ابھی نہیں بتایا گیا)۔',
    customerSuppliesParts
      ? 'پرزوں یا سامان کی قیمت شامل نہیں کیونکہ آپ خود فراہم کریں گے۔'
      : materialCost
        ? 'عام پرزوں یا سامان کا ممکنہ خرچ شامل ہے۔'
        : 'اس میں صرف معائنہ اور مزدوری شامل ہے؛ ضرورت پڑنے پر پرزوں کی قیمت الگ ہو سکتی ہے۔',
  ];

  const priceFactorsEn = [
    'Exact spare part brand, quality, or additional damaged components found on site',
    'Urgent/same-hour visits, late-evening work, or difficult access (e.g., high outdoor AC unit or concealed pipes)',
    'Additional rooms, units, or wiring/plumbing points discovered during inspection',
    'Whether you supply your own materials/parts (lowers total cost)',
  ];

  const priceFactorsUr = [
    'پرزوں یا سامان کا برانڈ، معیار یا معائنے کے دوران سامنے آنے والی اضافی خرابی',
    'فوری وزٹ، رات کا وقت یا مشکل جگہ (مثلاً اونچا آؤٹ ڈور یونٹ یا دیوار کے اندر پائپ)',
    'اضافی کمرے، یونٹس یا وائرنگ/پلمبنگ پوائنٹس',
    'اگر آپ خود سامان فراہم کریں تو کل لاگت کم ہو سکتی ہے',
  ];

  return {
    canEstimate: true,
    currency: 'PKR',
    category: cleanCat,
    city: city || null,
    area: area || null,
    complexity: complexityInfo.value,
    minPrice,
    maxPrice,
    expectedRangeLabel: `PKR ${formatPkr(minPrice)} – ${formatPkr(maxPrice)}`,
    laborCost: {
      min: laborMin,
      max: laborMax,
      noteEn: usesConfigurableBaseline
        ? 'Estimated technician visit & labor (based on configurable baseline).'
        : `Estimated technician visit & labor (anchored to ${stats.workerRateCount} Kaarigar worker rate(s)).`,
      noteUr: usesConfigurableBaseline
        ? 'کاریگر کا وزٹ اور مزدوری (بنیادی ریٹ کے مطابق)۔'
        : `کاریگر کا وزٹ اور مزدوری (Kaarigar کے ${stats.workerRateCount} کاریگر ریٹ کے مطابق)۔`,
    },
    materialCost,
    confidenceLevel,
    reliabilityNoticeEn,
    reliabilityNoticeUr,
    dataSummary: {
      dataSource,
      workerRateCount: stats.workerRateCount,
      areaWorkerCount: stats.areaWorkerCount,
      completedBookingCount: stats.completedBookingCount,
      usesConfigurableBaseline,
    },
    assumptionsEn,
    assumptionsUr,
    priceFactorsEn,
    priceFactorsUr,
    needsFollowUp: followUpQuestions.length > 0,
    followUpQuestions,
    disclaimerEn: DISCLAIMER_EN,
    disclaimerUr: DISCLAIMER_UR,
    usedAiEnhancement: false,
    locale: String(locale || 'en').toLowerCase().startsWith('ur') ? 'ur' : 'en',
  };
}

/**
 * Full backend entry point: inspects PostgreSQL for real pricing signals and
 * returns a transparent, preliminary PKR estimate.
 */
async function estimateFairPriceForJob(params = {}) {
  const category = VALID_CATEGORIES.includes(params.category)
    ? params.category
    : null;

  let dbStats = null;
  if (category) {
    dbStats = await fetchDatabasePricingStats({
      category,
      city: params.city || '',
      area: params.area || '',
    });
  }

  return computePriceEstimate({
    ...params,
    category,
    dbStats,
  });
}

module.exports = {
  CONFIGURABLE_BASELINES,
  COMPLEXITY_MULTIPLIERS,
  fetchDatabasePricingStats,
  computePriceEstimate,
  estimateFairPriceForJob,
};
