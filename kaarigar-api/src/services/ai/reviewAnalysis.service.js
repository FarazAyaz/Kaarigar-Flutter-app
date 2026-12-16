const prisma = require('../../utils/prisma');
const AppError = require('../../utils/AppError');
const geminiProvider = require('./geminiProvider');
const openaiProvider = require('./openaiProvider');

const MIN_REVIEWS_FOR_INSIGHTS = 3;
const DEFAULT_ANALYSIS_LIMIT = 100;
const MAX_ANALYSIS_LIMIT = 200;

const SUPPORTED_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const CATEGORY_LABELS = {
  electrician: { en: 'Electrician', ur: 'الیکٹریشن' },
  plumber: { en: 'Plumber', ur: 'پلمبر' },
  ac: { en: 'AC Technician', ur: 'اے سی ٹیکنیشن' },
  carpenter: { en: 'Carpenter', ur: 'بڑھئی' },
  mechanic: { en: 'Mechanic', ur: 'مکینک' },
  painter: { en: 'Painter', ur: 'پینٹر' },
};

const NEGATION_TOKENS = new Set([
  'not',
  'no',
  'never',
  'didnt',
  "didn't",
  'dont',
  "don't",
  'isnt',
  "isn't",
  'wasnt',
  "wasn't",
  'nahi',
  'naheen',
  'nhi',
  'na',
  'mat',
  'bilkul nahi',
  'نہیں',
  'نہ',
  'مت',
]);

const POSITIVE_KEYWORDS = [
  // English
  'good',
  'great',
  'excellent',
  'awesome',
  'amazing',
  'best',
  'neat',
  'clean',
  'fast',
  'quick',
  'punctual',
  'polite',
  'respectful',
  'honest',
  'fair',
  'reasonable',
  'professional',
  'skilled',
  'expert',
  'reliable',
  'satisfied',
  'recommended',
  'recommend',
  'helpful',
  'smooth',
  'solved',
  'fixed',
  'proper',
  'properly',
  // Roman Urdu
  'acha',
  'achha',
  'accha',
  'achi',
  'achay',
  'zabardast',
  'behtareen',
  'behtreen',
  'shukriya',
  'khush',
  'saaf',
  'suthra',
  'waqt',
  'tameez',
  'tameezdar',
  'imaandar',
  'imandar',
  'munasib',
  'kamal',
  'mahir',
  'theek',
  'bilkul theek',
  'mutmain',
  'pasand',
  'bahut acha',
  'bohat acha',
  // Urdu script
  'اچھا',
  'بہترین',
  'زبردست',
  'شکریہ',
  'خوش',
  'صاف',
  'ستھرا',
  'مناسب',
  'ایماندار',
  'ماہر',
  'مطمئن',
  'پابند',
  'قابل اعتماد',
  'پسند',
  'تعاون',
  'فوری',
  'شائستہ',
  'ٹھیک',
];

const NEGATIVE_KEYWORDS = [
  // English
  'bad',
  'worst',
  'poor',
  'terrible',
  'horrible',
  'awful',
  'late',
  'delay',
  'delayed',
  'rude',
  'disrespectful',
  'unprofessional',
  'expensive',
  'overcharged',
  'overcharge',
  'dirty',
  'mess',
  'messy',
  'slow',
  'careless',
  'incomplete',
  'broken',
  'failed',
  'disappointed',
  'unsatisfied',
  'cancel',
  'cancelled',
  'ignored',
  'unresponsive',
  'fraud',
  'fake',
  'waste',
  'dishonest',
  // Roman Urdu
  'bura',
  'buri',
  'bekar',
  'ghatiya',
  'kharab',
  'kharaab',
  'ganda',
  'gandi',
  'der',
  'dair',
  'mehanga',
  'mehnga',
  'zyada',
  'ziada',
  'badtameez',
  'badtameezi',
  'laparwah',
  'laparwahi',
  'masla',
  'pareshan',
  'adhoora',
  'toota',
  'jhoot',
  'dhoka',
  'waqt par nahi',
  'time par nahi',
  'kaam kharab',
  'paisay zyada',
  'paise ziada',
  // Urdu script
  'برا',
  'خراب',
  'گندا',
  'دیر',
  'لیٹ',
  'مہنگا',
  'بدتمیز',
  'بدتمیزی',
  'لاپرواہ',
  'لاپرواہی',
  'مایوس',
  'مسئلہ',
  'ناقص',
  'ادھورا',
  'بیکار',
  'زیادہ پیسے',
  'غلط',
  'دھوکہ',
];

const NEUTRAL_HINTS = [
  'okay',
  'ok',
  'average',
  'normal',
  'so-so',
  'decent',
  'guzara',
  'guzara tha',
  'theek thaak',
  'thik thak',
  'normal tha',
  'ٹھیک ٹھاک',
  'گزارا',
  'معمولی',
  'درمیانہ',
];

/**
 * Eight required review themes with bilingual labels, keywords, tags, and practical coaching tips.
 */
const THEME_DEFINITIONS = [
  {
    key: 'punctuality',
    labelEn: 'Punctuality',
    labelUr: 'وقت کی پابندی',
    aspectField: 'punctualityRating',
    keywords: [
      'on time',
      'punctual',
      'early',
      'timely',
      'quick',
      'fast',
      'late',
      'delay',
      'delayed',
      'waiting',
      'waited',
      'waqt',
      'time par',
      'time pe',
      'waqt par',
      'der',
      'dair',
      'jaldi',
      'وقت',
      'پابند',
      'دیر',
      'لیٹ',
      'جلدی',
    ],
    tagAliases: ['on time', 'punctual', 'late', 'delayed', 'fast'],
    improvementEn: 'Confirm arrival times clearly before leaving and update customers if delayed.',
    improvementUr: 'نکلنے سے پہلے آنے کا وقت واضح کریں اور تاخیر کی صورت میں صارف کو اطلاع دیں۔',
  },
  {
    key: 'professional_behavior',
    labelEn: 'Professional behavior',
    labelUr: 'پیشہ ورانہ رویہ',
    aspectField: 'behaviourRating',
    keywords: [
      'polite',
      'respectful',
      'friendly',
      'professional',
      'manners',
      'behavior',
      'behaviour',
      'attitude',
      'rude',
      'disrespectful',
      'unprofessional',
      'tameez',
      'tameezdar',
      'akhlaq',
      'shaishta',
      'badtameez',
      'badtameezi',
      'رویہ',
      'اخلاق',
      'شائستہ',
      'بدتمیز',
      'بدتمیزی',
      'پیشہ ورانہ',
    ],
    tagAliases: ['polite', 'respectful', 'professional', 'rude', 'helpful'],
    improvementEn: 'Keep communication respectful, explain steps politely, and stay patient with questions.',
    improvementUr: 'گفتگو میں شائستگی رکھیں، کام کی تفصیل نرمی سے سمجھائیں اور صارف کے سوالات سنیں۔',
  },
  {
    key: 'work_quality',
    labelEn: 'Work quality',
    labelUr: 'کام کا معیار',
    aspectField: 'qualityRating',
    keywords: [
      'quality',
      'work',
      'workmanship',
      'neat',
      'skill',
      'skilled',
      'expert',
      'proper',
      'fixed',
      'repaired',
      'wiring',
      'installation',
      'broken',
      'incomplete',
      'sloppy',
      'kaam',
      'mahir',
      'khalis',
      'mazboot',
      'adhoora',
      'kharab',
      'کام',
      'معیار',
      'ماہر',
      'مضبوط',
      'خراب',
      'ناقص',
      'ادھورا',
    ],
    tagAliases: ['great work', 'neat work', 'skilled', 'quality', 'poor work'],
    improvementEn: 'Test the repair with the customer before finishing to confirm everything works smoothly.',
    improvementUr: 'کام مکمل کرنے سے پہلے صارف کے سامنے مرمت کی جانچ کر کے تسلی کروائیں۔',
  },
  {
    key: 'pricing',
    labelEn: 'Pricing',
    labelUr: 'مناسب نرخ',
    aspectField: 'priceRating',
    keywords: [
      'price',
      'pricing',
      'rate',
      'rates',
      'cost',
      'charge',
      'charged',
      'overcharged',
      'overcharge',
      'expensive',
      'cheap',
      'affordable',
      'fair',
      'reasonable',
      'bill',
      'paisay',
      'paise',
      'qeemat',
      'kharcha',
      'mehanga',
      'mehnga',
      'munasib',
      'sasta',
      'قیمت',
      'نرخ',
      'مناسب',
      'مہنگا',
      'پیسے',
      'خرچہ',
    ],
    tagAliases: ['fair price', 'reasonable', 'overcharged', 'expensive'],
    improvementEn: 'Agree on estimated labor and part charges upfront before starting the repair.',
    improvementUr: 'کام شروع کرنے سے پہلے مزدوری اور پرزوں کے متوقع خرچ پر واضح اتفاق کریں۔',
  },
  {
    key: 'communication',
    labelEn: 'Communication',
    labelUr: 'رابطہ اور وضاحت',
    aspectField: null,
    keywords: [
      'communication',
      'explained',
      'explain',
      'clear',
      'responsive',
      'reply',
      'replied',
      'update',
      'updated',
      'call',
      'message',
      'ignored',
      'unresponsive',
      'guided',
      'baat',
      'samjhaya',
      'jawab',
      'rabta',
      'bataya',
      'رابطہ',
      'وضاحت',
      'جواب',
      'سمجھایا',
      'بات',
    ],
    tagAliases: ['responsive', 'clear communication', 'helpful'],
    improvementEn: 'Reply promptly to messages and briefly explain what caused the fault and how it was fixed.',
    improvementUr: 'پیغامات کا بروقت جواب دیں اور مسئلے کی وجہ اور حل سادہ الفاظ میں بتائیں۔',
  },
  {
    key: 'cleanliness',
    labelEn: 'Cleanliness',
    labelUr: 'صفائی',
    aspectField: null,
    keywords: [
      'clean',
      'cleanliness',
      'tidy',
      'neat',
      'mess',
      'messy',
      'dirty',
      'dust',
      'garbage',
      'saaf',
      'suthra',
      'safai',
      'ganda',
      'gandi',
      'kachra',
      'صفائی',
      'صاف',
      'ستھرا',
      'گندا',
      'کچرا',
    ],
    tagAliases: ['clean', 'tidy', 'messy', 'clean work'],
    improvementEn: 'Clean up dust, wire scraps, and leftover debris once the job is complete.',
    improvementUr: 'کام ختم ہونے کے بعد گرد، تاروں کے ٹکڑے اور بچا ہوا کچرا صاف کر کے جائیں۔',
  },
  {
    key: 'reliability',
    labelEn: 'Reliability',
    labelUr: 'قابلِ اعتماد ہونا',
    aspectField: null,
    keywords: [
      'reliable',
      'trust',
      'trustworthy',
      'trusted',
      'honest',
      'dependable',
      'promise',
      'promised',
      'showed up',
      'cancel',
      'cancelled',
      'fraud',
      'fake',
      'dishonest',
      'imaandar',
      'imandar',
      'bharosa',
      'qabil e aitmad',
      'dhoka',
      'jhoot',
      'قابل اعتماد',
      'بھروسہ',
      'ایماندار',
      'دھوکہ',
      'جھوٹ',
    ],
    tagAliases: ['reliable', 'honest', 'trustworthy', 'verified'],
    improvementEn: 'Only accept bookings you can fulfill on schedule and stick to agreed commitments.',
    improvementUr: 'صرف وہی بکنگ قبول کریں جو آپ وقت پر مکمل کر سکیں اور کیے گئے وعدے پورے کریں۔',
  },
  {
    key: 'customer_satisfaction',
    labelEn: 'Customer satisfaction',
    labelUr: 'صارف کا اطمینان',
    aspectField: null,
    keywords: [
      'satisfied',
      'satisfaction',
      'happy',
      'recommend',
      'recommended',
      'pleased',
      'disappointed',
      'unsatisfied',
      'regret',
      'khush',
      'mutmain',
      'pasand',
      'pareshan',
      'shukriya',
      'مطمئن',
      'خوش',
      'پسند',
      'مایوس',
      'شکریہ',
    ],
    tagAliases: ['recommended', 'satisfied', 'happy'],
    improvementEn: 'Follow up with a final check after finishing so customers feel confident in the work.',
    improvementUr: 'کام کے بعد صارف سے آخری بار تسلی پوچھ لیں تاکہ وہ کام سے مکمل مطمئن ہوں۔',
  },
];

// Simple in-memory TTL cache (10 minutes) for bilingual narrative summaries.
const reviewInsightsCache = new Map();
const CACHE_TTL_MS = 10 * 60 * 1000;

function getCachedInsight(key) {
  const entry = reviewInsightsCache.get(key);
  if (!entry) return null;
  if (Date.now() > entry.expiresAt) {
    reviewInsightsCache.delete(key);
    return null;
  }
  return entry.value;
}

function setCachedInsight(key, value) {
  if (reviewInsightsCache.size > 100) {
    const firstKey = reviewInsightsCache.keys().next().value;
    if (firstKey) reviewInsightsCache.delete(firstKey);
  }
  reviewInsightsCache.set(key, { value, expiresAt: Date.now() + CACHE_TTL_MS });
}

function normalizeReviewText(text) {
  return String(text || '')
    .toLowerCase()
    .replace(/[^\p{L}\p{N}\s'-]/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function tokenize(text) {
  const clean = normalizeReviewText(text);
  return clean ? clean.split(' ') : [];
}

/**
 * Checks whether a phrase appears in normalized text, and whether a negation token
 * immediately precedes it (e.g., "not good", "acha nahi", "اچھا نہیں").
 */
function findPhrasePolarity(normalizedText, tokens, phrase) {
  const cleanPhrase = normalizeReviewText(phrase);
  if (!cleanPhrase) return { matched: false, negated: false };

  const paddedText = ` ${normalizedText} `;
  const paddedPhrase = ` ${cleanPhrase} `;
  const idx = paddedText.indexOf(paddedPhrase);
  if (idx === -1) return { matched: false, negated: false };

  // Inspect nearby tokens before and after the phrase to catch English and Urdu negations.
  const phraseTokens = cleanPhrase.split(' ');
  const firstWord = phraseTokens[0];
  let negated = false;

  for (let i = 0; i < tokens.length; i += 1) {
    if (tokens[i] === firstWord) {
      const prev1 = tokens[i - 1];
      const prev2 = tokens[i - 2];
      const next1 = tokens[i + phraseTokens.length];
      if (
        (prev1 && NEGATION_TOKENS.has(prev1)) ||
        (prev2 && NEGATION_TOKENS.has(prev2)) ||
        (next1 && (next1 === 'nahi' || next1 === 'nhi' || next1 === 'na' || next1 === 'نہیں'))
      ) {
        negated = true;
        break;
      }
    }
  }

  return { matched: true, negated };
}

/**
 * Deterministic rule-based sentiment & theme classifier for English, Urdu, Roman Urdu, and mixed text.
 */
function classifySingleReviewRuleBased(review) {
  const combinedText = [review.comment, review.voiceTranscript, ...(review.tags || [])]
    .filter(Boolean)
    .join(' ');
  const normalizedText = normalizeReviewText(combinedText);
  const tokens = tokenize(combinedText);

  let posScore = 0;
  let negScore = 0;
  const matchedPositiveKeywords = [];
  const matchedNegativeKeywords = [];

  for (const kw of POSITIVE_KEYWORDS) {
    const res = findPhrasePolarity(normalizedText, tokens, kw);
    if (res.matched) {
      if (res.negated) {
        negScore += 1.5;
        matchedNegativeKeywords.push(`not ${kw}`);
      } else {
        posScore += 1;
        matchedPositiveKeywords.push(kw);
      }
    }
  }

  for (const kw of NEGATIVE_KEYWORDS) {
    const res = findPhrasePolarity(normalizedText, tokens, kw);
    if (res.matched) {
      if (res.negated) {
        posScore += 0.5;
      } else {
        negScore += 1.5;
        matchedNegativeKeywords.push(kw);
      }
    }
  }

  let hasNeutralHint = false;
  for (const hint of NEUTRAL_HINTS) {
    if (findPhrasePolarity(normalizedText, tokens, hint).matched) {
      hasNeutralHint = true;
      break;
    }
  }

  // Factor in numeric rating carefully when text alone is absent or ambiguous.
  const rating = typeof review.rating === 'number' ? review.rating : null;
  if (rating !== null) {
    if (rating >= 4 && negScore === 0) posScore += 1.5;
    else if (rating <= 2) negScore += 1.5;
    else if (rating === 3 && posScore === 0 && negScore === 0) hasNeutralHint = true;
  }

  let sentiment = 'neutral';
  if (posScore > negScore && (posScore - negScore >= 0.5 || (!hasNeutralHint && posScore >= 1))) {
    sentiment = 'positive';
  } else if (negScore > posScore && negScore >= 1) {
    sentiment = 'negative';
  } else if (hasNeutralHint || posScore === negScore) {
    sentiment = 'neutral';
  } else if (rating !== null) {
    if (rating >= 4) sentiment = 'positive';
    else if (rating <= 2) sentiment = 'negative';
  }

  // Identify themes ONLY when backed by review text, tags, or aspect ratings present on that review.
  const tagSet = new Set((review.tags || []).map((t) => normalizeReviewText(t)));
  const detectedThemes = [];

  for (const theme of THEME_DEFINITIONS) {
    let matchedByText = false;
    for (const kw of theme.keywords) {
      if (findPhrasePolarity(normalizedText, tokens, kw).matched) {
        matchedByText = true;
        break;
      }
    }
    const matchedByTag = theme.tagAliases.some((alias) => tagSet.has(normalizeReviewText(alias)));
    const aspectValue =
      theme.aspectField && typeof review[theme.aspectField] === 'number'
        ? review[theme.aspectField]
        : null;

    if (!matchedByText && !matchedByTag && aspectValue === null) {
      continue;
    }

    // Determine whether this theme appears as praise or complaint in this review.
    let themePolarity = sentiment;
    if (aspectValue !== null) {
      if (aspectValue >= 4) themePolarity = 'positive';
      else if (aspectValue <= 2) themePolarity = 'negative';
      else themePolarity = 'neutral';
    } else if (matchedByText && theme.key === 'punctuality') {
      if (
        findPhrasePolarity(normalizedText, tokens, 'late').matched ||
        findPhrasePolarity(normalizedText, tokens, 'der').matched ||
        findPhrasePolarity(normalizedText, tokens, 'dair').matched ||
        findPhrasePolarity(normalizedText, tokens, 'دیر').matched ||
        findPhrasePolarity(normalizedText, tokens, 'لیٹ').matched
      ) {
        themePolarity = 'negative';
      }
    } else if (matchedByText && theme.key === 'pricing') {
      if (
        findPhrasePolarity(normalizedText, tokens, 'expensive').matched ||
        findPhrasePolarity(normalizedText, tokens, 'overcharged').matched ||
        findPhrasePolarity(normalizedText, tokens, 'mehanga').matched ||
        findPhrasePolarity(normalizedText, tokens, 'mehnga').matched ||
        findPhrasePolarity(normalizedText, tokens, 'مہنگا').matched
      ) {
        themePolarity = 'negative';
      }
    }

    detectedThemes.push({
      key: theme.key,
      labelEn: theme.labelEn,
      labelUr: theme.labelUr,
      polarity: themePolarity,
    });
  }

  return {
    id: review.id || null,
    rating,
    sentiment,
    detectedThemes,
    matchedKeywordsCount: matchedPositiveKeywords.length + matchedNegativeKeywords.length,
  };
}

/**
 * Aggregates analyzed review items into distributions, positive themes, complaints, and coaching tips.
 * Never fabricates themes or percentages when data is empty or below threshold.
 */
function aggregateAnalyzedReviews(analyzedItems, rawReviews, { insufficientThreshold = MIN_REVIEWS_FOR_INSIGHTS } = {}) {
  const totalReviews = rawReviews.length;
  const distribution = { positive: 0, neutral: 0, negative: 0 };
  const themeBuckets = new Map();

  for (const def of THEME_DEFINITIONS) {
    themeBuckets.set(def.key, {
      key: def.key,
      labelEn: def.labelEn,
      labelUr: def.labelUr,
      totalMentions: 0,
      positiveCount: 0,
      neutralCount: 0,
      negativeCount: 0,
      improvementEn: def.improvementEn,
      improvementUr: def.improvementUr,
    });
  }

  let ratingSum = 0;
  let ratingCount = 0;

  rawReviews.forEach((raw, idx) => {
    const item = analyzedItems[idx];
    distribution[item.sentiment] += 1;

    if (typeof raw.rating === 'number' && raw.rating >= 1 && raw.rating <= 5) {
      ratingSum += raw.rating;
      ratingCount += 1;
    }

    for (const t of item.detectedThemes) {
      const bucket = themeBuckets.get(t.key);
      if (!bucket) continue;
      bucket.totalMentions += 1;
      if (t.polarity === 'positive') bucket.positiveCount += 1;
      else if (t.polarity === 'negative') bucket.negativeCount += 1;
      else bucket.neutralCount += 1;
    }
  });

  const averageRating =
    ratingCount > 0 ? Number((ratingSum / ratingCount).toFixed(2)) : null;

  const praisedQualities = [];
  const negativeThemes = [];
  const improvementSuggestions = [];

  for (const bucket of themeBuckets.values()) {
    if (bucket.totalMentions === 0) continue;

    if (bucket.positiveCount > 0 && bucket.positiveCount >= bucket.negativeCount) {
      praisedQualities.push({
        key: bucket.key,
        labelEn: bucket.labelEn,
        labelUr: bucket.labelUr,
        count: bucket.positiveCount,
      });
    }

    if (bucket.negativeCount > 0) {
      negativeThemes.push({
        key: bucket.key,
        labelEn: bucket.labelEn,
        labelUr: bucket.labelUr,
        count: bucket.negativeCount,
      });
      improvementSuggestions.push({
        themeKey: bucket.key,
        en: bucket.improvementEn,
        ur: bucket.improvementUr,
      });
    }
  }

  praisedQualities.sort((a, b) => b.count - a.count);
  negativeThemes.sort((a, b) => b.count - a.count);

  const hasSufficientData = totalReviews >= insufficientThreshold;

  // Helpful, non-fabricated coaching message when negative themes exist.
  if (hasSufficientData && improvementSuggestions.length === 0 && distribution.positive > 0) {
    improvementSuggestions.push({
      themeKey: 'consistency',
      en: 'Keep arriving on time and confirming charges upfront to maintain your high customer rating.',
      ur: 'اپنی اعلیٰ ریٹنگ برقرار رکھنے کے لیے وقت کی پابندی اور کام سے پہلے نرخ کی وضاحت جاری رکھیں۔',
    });
  }

  let insufficientDataMessageEn = null;
  let insufficientDataMessageUr = null;
  if (totalReviews === 0) {
    insufficientDataMessageEn =
      'No customer reviews yet. Insights will appear once completed jobs receive real feedback.';
    insufficientDataMessageUr =
      'ابھی تک کوئی صارف رائے موجود نہیں۔ مکمل ہونے والے کاموں پر رائے آنے کے بعد تجزیہ یہاں نظر آئے گا۔';
  } else if (!hasSufficientData) {
    insufficientDataMessageEn = `Only ${totalReviews} review${totalReviews === 1 ? '' : 's'} found. At least ${insufficientThreshold} real reviews are needed before reliable trends are shown.`;
    insufficientDataMessageUr = `ابھی صرف ${totalReviews} آراء موجود ہیں۔ مستند رجحان اور تجزیہ دکھانے کے لیے کم از کم ${insufficientThreshold} حقیقی آراء درکار ہیں۔`;
  }

  const positiveShare =
    hasSufficientData && totalReviews > 0
      ? Math.round((distribution.positive / totalReviews) * 100)
      : null;

  return {
    totalReviews,
    averageRating,
    hasSufficientData,
    minimumReviewsRequired: insufficientThreshold,
    insufficientDataMessageEn,
    insufficientDataMessageUr,
    sentimentDistribution: distribution,
    positiveSharePercent: positiveShare,
    praisedQualities: praisedQualities.slice(0, 5),
    commonComplaints: negativeThemes.slice(0, 5),
    improvementSuggestions: improvementSuggestions.slice(0, 4),
  };
}

function buildRuleBasedNarrative(summary, role = 'worker') {
  if (summary.totalReviews === 0) {
    return {
      summaryEn: 'No reviews have been submitted yet.',
      summaryUr: 'ابھی تک کوئی رائے جمع نہیں کی گئی۔',
    };
  }
  if (!summary.hasSufficientData) {
    return {
      summaryEn: summary.insufficientDataMessageEn,
      summaryUr: summary.insufficientDataMessageUr,
    };
  }

  const topPraise = summary.praisedQualities[0];
  const topIssue = summary.commonComplaints[0];
  const subjectEn = role === 'admin' ? 'Marketplace reviews show' : 'Your reviews show';
  const subjectUr = role === 'admin' ? 'مارکیٹ پلیس کی آراء کے مطابق' : 'آپ کی آراء کے مطابق';

  const partsEn = [
    `${subjectEn} ${summary.sentimentDistribution.positive} positive, ${summary.sentimentDistribution.neutral} neutral, and ${summary.sentimentDistribution.negative} negative out of ${summary.totalReviews} reviews.`,
  ];
  const partsUr = [
    `${subjectUr} کل ${summary.totalReviews} آراء میں سے ${summary.sentimentDistribution.positive} مثبت، ${summary.sentimentDistribution.neutral} غیر جانبدار اور ${summary.sentimentDistribution.negative} منفی ہیں۔`,
  ];

  if (topPraise) {
    partsEn.push(`Customers most frequently praised ${topPraise.labelEn.toLowerCase()}.`);
    partsUr.push(`صارفین نے سب سے زیادہ ${topPraise.labelUr} کی تعریف کی ہے۔`);
  }
  if (topIssue) {
    partsEn.push(`Recurring concerns mention ${topIssue.labelEn.toLowerCase()}.`);
    partsUr.push(`کچھ آراء میں ${topIssue.labelUr} سے متعلق شکایت سامنے آئی ہے۔`);
  }

  return {
    summaryEn: partsEn.join(' '),
    summaryUr: partsUr.join(' '),
  };
}

/**
 * Optionally enriches ONLY the natural-language summary using a configured AI provider.
 * Numeric counts, ratings, and detected themes always remain anchored to deterministic DB data.
 */
async function enhanceSummaryWithAiIfConfigured(aggregate, anonymizedSamples, role) {
  const provider = geminiProvider.isConfigured()
    ? { name: 'gemini', client: geminiProvider }
    : openaiProvider.isConfigured()
      ? { name: 'openai', client: openaiProvider }
      : null;

  const fallbackNarrative = buildRuleBasedNarrative(aggregate, role);
  if (!provider || !aggregate.hasSufficientData || anonymizedSamples.length === 0) {
    return {
      ...fallbackNarrative,
      source: 'fallback',
      usedFallback: true,
      provider: 'rule-based',
      analysisModeNoticeEn: 'Rule-based bilingual analysis (no external AI key required).',
      analysisModeNoticeUr: 'قواعد پر مبنی دو لسانی تجزیہ (کسی بیرونی API کلید کی ضرورت نہیں)۔',
    };
  }

  const cacheKey = JSON.stringify({
    role,
    total: aggregate.totalReviews,
    dist: aggregate.sentimentDistribution,
    praise: aggregate.praisedQualities.map((p) => `${p.key}:${p.count}`),
    complaints: aggregate.commonComplaints.map((c) => `${c.key}:${c.count}`),
  });
  const cached = getCachedInsight(cacheKey);
  if (cached) return cached;

  const systemPrompt = [
    'You summarize verified customer reviews for Kaarigar (home services in Pakistan).',
    'Never invent ratings, counts, complaints, or percentages that are not in the JSON input.',
    'Keep each summary to 2 concise, supportive sentences.',
    'Return ONLY JSON with keys: summaryEn (string), summaryUr (simple Urdu string).',
  ].join(' ');

  const payload = {
    role,
    totalReviews: aggregate.totalReviews,
    averageRating: aggregate.averageRating,
    sentimentDistribution: aggregate.sentimentDistribution,
    praisedQualities: aggregate.praisedQualities.map((p) => p.labelEn),
    commonComplaints: aggregate.commonComplaints.map((c) => c.labelEn),
    sampleComments: anonymizedSamples.slice(0, 8),
  };

  try {
    let aiResult;
    if (provider.name === 'gemini') {
      aiResult = await geminiProvider.generateJson({
        systemPrompt,
        contents: [{ role: 'user', parts: [{ text: JSON.stringify(payload) }] }],
        temperature: 0.2,
      });
    } else {
      aiResult = await openaiProvider.generateJson({
        systemPrompt,
        messages: [{ role: 'user', content: JSON.stringify(payload) }],
        temperature: 0.2,
      });
    }

    const summaryEn = typeof aiResult?.summaryEn === 'string' && aiResult.summaryEn.trim()
      ? aiResult.summaryEn.trim()
      : fallbackNarrative.summaryEn;
    const summaryUr = typeof aiResult?.summaryUr === 'string' && aiResult.summaryUr.trim()
      ? aiResult.summaryUr.trim()
      : fallbackNarrative.summaryUr;

    const response = {
      summaryEn,
      summaryUr,
      source: 'ai',
      usedFallback: false,
      provider: provider.name,
      analysisModeNoticeEn: 'AI-assisted summary grounded strictly in verified database reviews.',
      analysisModeNoticeUr: 'ڈیٹا بیس میں موجود حقیقی آراء پر مبنی AI خلاصہ۔',
    };
    setCachedInsight(cacheKey, response);
    return response;
  } catch (_) {
    return {
      ...fallbackNarrative,
      source: 'fallback',
      usedFallback: true,
      provider: 'rule-based',
      analysisModeNoticeEn: 'Rule-based bilingual analysis (live AI unavailable, fallback active).',
      analysisModeNoticeUr: 'قواعد پر مبنی دو لسانی تجزیہ (لائیو AI دستیاب نہ ہونے پر فال بیک فعال)۔',
    };
  }
}

/**
 * Direct analysis endpoint helper (POST /ai/reviews/analyze).
 */
async function analyzeReviewsBatch(reviewsInput) {
  const normalizedInput = reviewsInput.map((item, idx) => ({
    id: item.id || `item_${idx + 1}`,
    rating: typeof item.rating === 'number' ? item.rating : null,
    comment: item.comment || item.text || '',
    voiceTranscript: item.voiceTranscript || '',
    tags: Array.isArray(item.tags) ? item.tags : [],
    qualityRating: item.qualityRating ?? null,
    punctualityRating: item.punctualityRating ?? null,
    priceRating: item.priceRating ?? null,
    behaviourRating: item.behaviourRating ?? null,
  }));

  const perReview = normalizedInput.map((item) => classifySingleReviewRuleBased(item));
  const aggregate = aggregateAnalyzedReviews(perReview, normalizedInput, {
    insufficientThreshold: MIN_REVIEWS_FOR_INSIGHTS,
  });

  const narrative = await enhanceSummaryWithAiIfConfigured(
    aggregate,
    normalizedInput.map((r) => r.comment).filter(Boolean),
    'batch'
  );

  return {
    ...aggregate,
    ...narrative,
    items: perReview.map((item) => ({
      id: item.id,
      rating: item.rating,
      sentiment: item.sentiment,
      themes: item.detectedThemes,
    })),
  };
}

/**
 * Worker-only summary using only real, non-hidden reviews belonging to the authenticated worker.
 */
async function getWorkerFeedbackSummary(userId, options = {}) {
  const limit = Math.min(Math.max(Number(options.limit) || DEFAULT_ANALYSIS_LIMIT, 1), MAX_ANALYSIS_LIMIT);

  const workerProfile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      id: true,
      category: true,
      user: { select: { name: true } },
    },
  });

  if (!workerProfile) {
    throw new AppError('Worker profile not found.', 404);
  }

  const totalCount = await prisma.review.count({
    where: { workerId: workerProfile.id, isHidden: false },
  });

  const reviews = await prisma.review.findMany({
    where: { workerId: workerProfile.id, isHidden: false },
    orderBy: { createdAt: 'desc' },
    take: limit,
    select: {
      id: true,
      rating: true,
      comment: true,
      voiceTranscript: true,
      tags: true,
      qualityRating: true,
      punctualityRating: true,
      priceRating: true,
      behaviourRating: true,
      aiSentiment: true,
      createdAt: true,
    },
  });

  const analyzed = reviews.map((r) => classifySingleReviewRuleBased(r));
  const aggregate = aggregateAnalyzedReviews(analyzed, reviews);

  // Also preserve exact DB average over ALL non-hidden reviews if limit < totalCount.
  if (totalCount > reviews.length && totalCount > 0) {
    const ratingAgg = await prisma.review.aggregate({
      where: { workerId: workerProfile.id, isHidden: false },
      _avg: { rating: true },
    });
    aggregate.totalReviews = totalCount;
    aggregate.analyzedSampleSize = reviews.length;
    aggregate.averageRating = ratingAgg._avg.rating
      ? Number(ratingAgg._avg.rating.toFixed(2))
      : aggregate.averageRating;
  } else {
    aggregate.analyzedSampleSize = reviews.length;
  }

  const narrative = await enhanceSummaryWithAiIfConfigured(
    aggregate,
    reviews.map((r) => r.comment || r.voiceTranscript).filter(Boolean),
    'worker'
  );

  return {
    workerId: workerProfile.id,
    workerName: workerProfile.user?.name || '',
    category: workerProfile.category,
    ...aggregate,
    ...narrative,
  };
}

/**
 * Admin-only marketplace feedback insights across all real, non-hidden reviews (no customer PII).
 */
async function getAdminFeedbackInsights(options = {}) {
  const limit = Math.min(Math.max(Number(options.limit) || 150, 1), MAX_ANALYSIS_LIMIT);
  const categoryFilter = options.category && SUPPORTED_CATEGORIES.includes(options.category)
    ? options.category
    : null;

  const where = {
    isHidden: false,
    ...(categoryFilter ? { worker: { category: categoryFilter } } : {}),
  };

  const totalCount = await prisma.review.count({ where });
  const reviews = await prisma.review.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    take: limit,
    select: {
      id: true,
      rating: true,
      comment: true,
      voiceTranscript: true,
      tags: true,
      qualityRating: true,
      punctualityRating: true,
      priceRating: true,
      behaviourRating: true,
      createdAt: true,
      worker: {
        select: {
          category: true,
        },
      },
    },
  });

  const analyzed = reviews.map((r) => classifySingleReviewRuleBased(r));
  const aggregate = aggregateAnalyzedReviews(analyzed, reviews);
  aggregate.analyzedSampleSize = reviews.length;

  if (totalCount > reviews.length && totalCount > 0) {
    const ratingAgg = await prisma.review.aggregate({
      where,
      _avg: { rating: true },
    });
    aggregate.totalReviews = totalCount;
    aggregate.averageRating = ratingAgg._avg.rating
      ? Number(ratingAgg._avg.rating.toFixed(2))
      : aggregate.averageRating;
  }

  // Group category insights using actual database reviews per trade without inventing missing data.
  const categories = categoryFilter ? [categoryFilter] : SUPPORTED_CATEGORIES;
  const categoryBreakdown = categories.map((cat) => {
    const catPairs = [];
    reviews.forEach((rev, idx) => {
      if (rev.worker?.category === cat) {
        catPairs.push({ raw: rev, analyzed: analyzed[idx] });
      }
    });

    const catAggregate = aggregateAnalyzedReviews(
      catPairs.map((p) => p.analyzed),
      catPairs.map((p) => p.raw)
    );

    return {
      category: cat,
      labelEn: CATEGORY_LABELS[cat]?.en || cat,
      labelUr: CATEGORY_LABELS[cat]?.ur || cat,
      totalReviews: catAggregate.totalReviews,
      averageRating: catAggregate.averageRating,
      hasSufficientData: catAggregate.hasSufficientData,
      sentimentDistribution: catAggregate.sentimentDistribution,
      topPositiveTheme: catAggregate.praisedQualities[0] || null,
      topNegativeTheme: catAggregate.commonComplaints[0] || null,
      insufficientDataMessageEn: catAggregate.insufficientDataMessageEn,
      insufficientDataMessageUr: catAggregate.insufficientDataMessageUr,
    };
  });

  // Top recurring service issues across negative themes.
  const frequentIssues = aggregate.commonComplaints.map((complaint) => ({
    key: complaint.key,
    labelEn: complaint.labelEn,
    labelUr: complaint.labelUr,
    count: complaint.count,
  }));

  const narrative = await enhanceSummaryWithAiIfConfigured(
    aggregate,
    reviews.map((r) => r.comment || r.voiceTranscript).filter(Boolean),
    'admin'
  );

  return {
    categoryFilter,
    ...aggregate,
    commonPositiveThemes: aggregate.praisedQualities,
    commonNegativeThemes: aggregate.commonComplaints,
    frequentlyReportedIssues: frequentIssues,
    categoryInsights: categoryBreakdown,
    ...narrative,
  };
}

module.exports = {
  MIN_REVIEWS_FOR_INSIGHTS,
  THEME_DEFINITIONS,
  classifySingleReviewRuleBased,
  aggregateAnalyzedReviews,
  analyzeReviewsBatch,
  getWorkerFeedbackSummary,
  getAdminFeedbackInsights,
};
