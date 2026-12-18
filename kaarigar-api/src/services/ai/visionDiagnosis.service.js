const fs = require('node:fs');
const { z } = require('zod');
const AppError = require('../../utils/AppError');
const gemini = require('./geminiProvider');
const { clampFairPrice } = require('./fairPrice');
const {
  applySafetyOverride,
  DISCLAIMER_EN,
  DISCLAIMER_UR,
} = require('./diagnosisEngine');

/**
 * Gemini Vision Image Diagnosis Service.
 *
 * Keeps image analysis honest, safe, and beginner-friendly:
 * - Validates real image magic bytes (JPG/PNG/WebP) before sending to Gemini.
 * - Identifies the ACTUAL object in the photo (e.g., laptop, AC, pipe, washing machine).
 * - Reports ONLY damage visibly supported by the image — never invents faults.
 * - Rejects blurry, unclear, or unrelated images and asks for a clearer/relevant photo.
 * - Handles missing GEMINI_API_KEY, rate limits (429), and API errors gracefully.
 */

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const VALID_URGENCIES = ['now', 'today', 'scheduled'];

const nullableShortText = z
  .union([z.string(), z.null(), z.undefined()])
  .transform((val) => {
    if (typeof val !== 'string') return null;
    const trimmed = val.trim();
    if (!trimmed || trimmed.toLowerCase() === 'null' || trimmed.toLowerCase() === 'none') {
      return null;
    }
    return trimmed;
  });

const nullableCategory = z
  .union([z.string(), z.null(), z.undefined()])
  .transform((val) => {
    if (typeof val !== 'string') return null;
    const normalized = val.trim().toLowerCase();
    return VALID_CATEGORIES.includes(normalized) ? normalized : null;
  });

const visionOutputSchema = z.object({
  imageStatus: z.enum(['relevant', 'unrelated', 'unclear']),
  detectedObject: nullableShortText,
  visibleIssue: nullableShortText,
  confidenceLevel: z.enum(['high', 'medium', 'low']).optional().default('medium'),
  confidence: z.coerce.number().min(0).max(1).optional(),
  suggestedServiceCategory: nullableCategory,
  clarificationNeeded: nullableShortText,
  clarificationNeededUr: nullableShortText,
  issueTitleEn: nullableShortText,
  issueTitleUr: nullableShortText,
  summaryEn: nullableShortText,
  summaryUr: nullableShortText,
  possibleCausesEn: z.array(z.string().max(180)).max(6).optional().default([]),
  possibleCausesUr: z.array(z.string().max(220)).max(6).optional().default([]),
  safeBasicChecksEn: z.array(z.string().max(200)).max(5).optional().default([]),
  safeBasicChecksUr: z.array(z.string().max(240)).max(5).optional().default([]),
  professionalTasksEn: z.array(z.string().max(200)).max(5).optional().default([]),
  professionalTasksUr: z.array(z.string().max(240)).max(5).optional().default([]),
  urgencySuggestion: z.enum(VALID_URGENCIES).optional().default('today'),
});

function confidenceNumberFromLevel(level, explicitNum) {
  if (typeof explicitNum === 'number' && !Number.isNaN(explicitNum)) {
    return Number(Math.max(0, Math.min(1, explicitNum)).toFixed(2));
  }
  if (level === 'high') return 0.85;
  if (level === 'low') return 0.35;
  return 0.65;
}

function confidenceLevelFromNumber(num) {
  if (typeof num !== 'number' || Number.isNaN(num)) return 'medium';
  if (num >= 0.78) return 'high';
  if (num < 0.5) return 'low';
  return 'medium';
}

function removeFilesQuietly(photoFiles) {
  for (const file of photoFiles) {
    if (file?.path) {
      try {
        fs.unlinkSync(file.path);
      } catch (_) {
        // Ignore cleanup errors
      }
    }
  }
}

function validateUploadedPhotos(photoFiles) {
  const validPhotos = [];
  for (const file of photoFiles.slice(0, 3)) {
    const check = gemini.validateImageFile(file.path);
    if (!check.valid) {
      removeFilesQuietly(photoFiles);
      throw new AppError(
        check.reason || 'Invalid image file. Please upload a clear JPG, PNG, or WebP photo.',
        400
      );
    }
    validPhotos.push({
      ...file,
      detectedMimeType: check.mimeType,
    });
  }
  return validPhotos;
}

function buildVisionSystemPrompt() {
  return [
    'You are Kaarigar AI Vision Diagnosis Assistant for home-service issues in Pakistan (English & Urdu).',
    'Kaarigar supports ONLY these 6 service categories: "electrician", "plumber", "ac", "carpenter", "mechanic", "painter".',
    '',
    'STRICT HONESTY & SAFETY RULES:',
    '1. Look carefully at the ACTUAL image(s). Identify the REAL main object shown (for example: "Laptop", "Split AC indoor unit", "Washing machine", "Under-sink water pipe", "Electrical switchboard", "Wooden door hinge", "Car battery", "Peeling bedroom wall", "Coffee cup", etc.).',
    '2. Describe ONLY damage, leaks, cracks, burns, rust, dampness, loose parts, or defects that are VISIBLY supported by the image. If no damage is visibly clear, set "visibleIssue" to null — NEVER invent damage, leaks, sparks, or internal technical faults you cannot see.',
    '3. If the image is blurry, too dark, obstructed, too far away, or unreadable:',
    '   - Set "imageStatus": "unclear", "suggestedServiceCategory": null, "confidenceLevel": "low", "confidence": 0.25.',
    '   - Set "clarificationNeeded" (English) and "clarificationNeededUr" (Urdu) politely asking the user to upload a clearer, well-lit close-up photo.',
    '4. If the image is UNRELATED to Kaarigar home-service trades (for example: a laptop, mobile phone, person, pet, food, scenery, random paper, or consumer electronics not covered by the 6 trades):',
    '   - Set "imageStatus": "unrelated", "detectedObject" to what the object ACTUALLY is (e.g., "Laptop"), "visibleIssue" ONLY if physical damage is clearly visible (otherwise null), "suggestedServiceCategory": null.',
    '   - Set "clarificationNeeded" (English) and "clarificationNeededUr" (Urdu) explaining what object was detected and asking the user to upload a relevant home-service photo (Electrician, Plumber, AC, Carpenter, Mechanic, or Painter).',
    '   - Leave possibleCausesEn/Ur, safeBasicChecksEn/Ur, and professionalTasksEn/Ur as empty arrays [].',
    '5. If the image IS relevant to one of the 6 Kaarigar trades:',
    '   - Set "imageStatus": "relevant", "detectedObject" to the exact equipment/area seen, "visibleIssue" to the visibly observed problem (or null if intact), and "suggestedServiceCategory" to the matching trade.',
    '   - Present possible causes cautiously — NEVER claim certainty.',
    '   - NEVER tell customers to open electrical panels, touch live wires, or repair gas lines themselves.',
    '   - If visible damage is not obvious from the photo alone, still ask a short helpful question in "clarificationNeeded".',
    '',
    'Return ONLY valid JSON matching this exact shape:',
    '{',
    '  "imageStatus": "relevant" | "unrelated" | "unclear",',
    '  "detectedObject": string | null,',
    '  "visibleIssue": string | null,',
    '  "confidenceLevel": "high" | "medium" | "low",',
    '  "confidence": number (0.0 to 1.0),',
    '  "suggestedServiceCategory": "electrician" | "plumber" | "ac" | "carpenter" | "mechanic" | "painter" | null,',
    '  "clarificationNeeded": string | null,',
    '  "clarificationNeededUr": string | null,',
    '  "issueTitleEn": string | null,',
    '  "issueTitleUr": string | null,',
    '  "summaryEn": string | null,',
    '  "summaryUr": string | null,',
    '  "possibleCausesEn": string[],',
    '  "possibleCausesUr": string[],',
    '  "safeBasicChecksEn": string[],',
    '  "safeBasicChecksUr": string[],',
    '  "professionalTasksEn": string[],',
    '  "professionalTasksUr": string[],',
    '  "urgencySuggestion": "now" | "today" | "scheduled"',
    '}',
  ].join('\n');
}

function buildClarificationPayload({
  visionStatus,
  detectedObject = null,
  visibleIssue = null,
  confidence = 0.25,
  confidenceLevel = 'low',
  clarificationEn,
  clarificationUr,
  titleEn,
  titleUr,
  summaryEn,
  summaryUr,
  photoUrls = [],
  transcript = null,
  locale = 'en',
  source = 'gemini_vision',
  usedFallback = false,
  fallbackNoticeEn = null,
  fallbackNoticeUr = null,
  imageAnalyzed = true,
}) {
  const preferUr = String(locale || '').toLowerCase().startsWith('ur');
  return {
    // Structured Vision fields
    detectedObject,
    visibleIssue,
    confidence: Number(confidence.toFixed(2)),
    confidenceLevel,
    suggestedServiceCategory: null,
    clarificationNeeded: preferUr ? clarificationUr : clarificationEn,
    clarificationNeededEn: clarificationEn,
    clarificationNeededUr: clarificationUr,
    visionStatus,
    imageAnalyzed,
    isRelevant: visionStatus === 'unrelated' ? false : null,
    // Compatible AI Diagnosis fields (no fake category/causes invented)
    issueTitle: preferUr ? titleUr : titleEn,
    issueTitleEn: titleEn,
    issueTitleUr: titleUr,
    explanation: preferUr ? summaryUr : summaryEn,
    summaryEn,
    summaryUr,
    urduBrief: summaryUr,
    category: null,
    urgencySuggestion: 'scheduled',
    priceMin: 0,
    priceMax: 0,
    currency: 'PKR',
    possibleCausesEn: [],
    possibleCausesUr: [],
    safeBasicChecksEn: [],
    safeBasicChecksUr: [],
    professionalTasksEn: [],
    professionalTasksUr: [],
    requiresProfessionalInspection: false,
    needsFollowUp: true,
    followUpQuestions: [],
    safetyAlert: {
      isDangerous: false,
      level: 'none',
      hazardType: null,
      titleEn: null,
      titleUr: null,
      warningEn: null,
      warningUr: null,
      immediateStepsEn: [],
      immediateStepsUr: [],
      emergencyNumbers: [],
    },
    disclaimerEn: DISCLAIMER_EN,
    disclaimerUr: DISCLAIMER_UR,
    transcript,
    photoUrls,
    source,
    usedFallback,
    fallbackNoticeEn,
    fallbackNoticeUr,
    locale: preferUr ? 'ur' : 'en',
  };
}

function buildGracefulUnavailableResponse({
  reasonCode,
  errorCode = null,
  hasTextOrHint,
  fallbackBaseline,
  photoUrls,
  audioTranscript,
  locale,
}) {
  const messages = {
    api_key_missing: {
      titleEn: 'Image Analysis Unavailable',
      titleUr: 'تصویر کا تجزیہ دستیاب نہیں',
      en: 'Image diagnosis is currently unavailable because GEMINI_API_KEY is not configured on the server. Please describe your problem in text or try again later.',
      ur: 'سرور پر GEMINI_API_KEY سیٹ نہ ہونے کی وجہ سے تصویر کا تجزیہ فی الحال دستیاب نہیں۔ براہ کرم مسئلہ لکھ کر بیان کریں یا بعد میں دوبارہ کوشش کریں۔',
    },
    rate_limited: {
      titleEn: 'Image Analysis Temporarily Busy',
      titleUr: 'تصویر کا تجزیہ عارضی طور پر مصروف ہے',
      en: 'Too many image diagnosis requests right now (API rate limit reached). Please wait a moment and try again, or describe your problem in text.',
      ur: 'اس وقت تصویر کی تشخیص کی حد پوری ہو گئی ہے۔ براہ کرم تھوڑی دیر بعد دوبارہ کوشش کریں یا مسئلہ لکھ کر بتائیں۔',
    },
    error: {
      titleEn: 'Could Not Analyze Image',
      titleUr: 'تصویر کا تجزیہ نہیں ہو سکا',
      en: 'We could not inspect the uploaded image right now. Please upload a clearer JPG/PNG photo and try again, or describe the problem in text.',
      ur: 'فی الحال اپ لوڈ کی گئی تصویر کا تجزیہ نہیں ہو سکا۔ براہ کرم صاف تصویر دوبارہ اپ لوڈ کریں یا مسئلہ لکھ کر بیان کریں۔',
    },
  };

  const msg = messages[reasonCode] || messages.error;
  const preferUr = String(locale || '').toLowerCase().startsWith('ur');

  // If the customer also typed a problem description or picked a category, keep
  // their honest text-based guidance while clearly stating the photo was NOT analyzed.
  if (hasTextOrHint && fallbackBaseline) {
    return {
      ...fallbackBaseline,
      detectedObject: null,
      visibleIssue: null,
      confidenceLevel: confidenceLevelFromNumber(fallbackBaseline.confidence),
      suggestedServiceCategory: fallbackBaseline.category,
      clarificationNeeded: preferUr ? msg.ur : msg.en,
      clarificationNeededEn: msg.en,
      clarificationNeededUr: msg.ur,
      visionStatus: reasonCode,
      visionErrorCode: errorCode,
      imageAnalyzed: false,
      isRelevant: null,
      transcript: audioTranscript || null,
      photoUrls,
      usedFallback: true,
      fallbackNoticeEn: msg.en,
      fallbackNoticeUr: msg.ur,
    };
  }

  // Photo-only request with no text: NEVER invent a trade or fault!
  return {
    ...buildClarificationPayload({
      visionStatus: reasonCode,
      detectedObject: null,
      visibleIssue: null,
      confidence: 0,
      confidenceLevel: 'low',
      clarificationEn: msg.en,
      clarificationUr: msg.ur,
      titleEn: msg.titleEn,
      titleUr: msg.titleUr,
      summaryEn: msg.en,
      summaryUr: msg.ur,
      photoUrls,
      transcript: audioTranscript || null,
      locale,
      source: 'fallback',
      usedFallback: true,
      fallbackNoticeEn: msg.en,
      fallbackNoticeUr: msg.ur,
      imageAnalyzed: false,
    }),
    visionErrorCode: errorCode,
  };
}

/**
 * Main Gemini Vision analysis entrypoint for uploaded diagnosis photo(s).
 * Accepts an optional `geminiClient` override for clean unit testing.
 */
async function analyzeDiagnosisImages({
  photoFiles = [],
  cleanText = '',
  audioTranscript = '',
  cleanAnswers = [],
  categoryHint = null,
  locale = 'en',
  fallbackBaseline = null,
  quotaAllowed = true,
  geminiClient = gemini,
}) {
  const validPhotos = validateUploadedPhotos(photoFiles);
  const photoUrls = validPhotos.map((f) => `/uploads/photos/${f.filename}`);
  const hasTextOrHint = Boolean(
    cleanText || audioTranscript || cleanAnswers.length > 0 || categoryHint
  );

  if (!geminiClient.isConfigured()) {
    return buildGracefulUnavailableResponse({
      reasonCode: 'api_key_missing',
      hasTextOrHint,
      fallbackBaseline,
      photoUrls,
      audioTranscript,
      locale,
    });
  }

  if (!quotaAllowed) {
    return buildGracefulUnavailableResponse({
      reasonCode: 'rate_limited',
      errorCode: 'GEMINI_RATE_LIMIT',
      hasTextOrHint,
      fallbackBaseline,
      photoUrls,
      audioTranscript,
      locale,
    });
  }

  const promptText = [
    `Preferred locale: ${locale}`,
    categoryHint ? `User category hint (verify against the actual image — ignore if image shows something else): ${categoryHint}` : '',
    cleanText ? `User description: ${cleanText}` : 'No text description provided — inspect the image directly.',
    audioTranscript ? `User voice transcript: ${audioTranscript}` : '',
    cleanAnswers.length > 0
      ? `Follow-up answers:\n${cleanAnswers.map((a, i) => `${i + 1}. ${a}`).join('\n')}`
      : '',
  ]
    .filter(Boolean)
    .join('\n');

  const userParts = [{ text: promptText }];
  for (const photo of validPhotos) {
    userParts.push(
      geminiClient.fileToInlinePart(photo.path, photo.detectedMimeType || photo.mimetype)
    );
  }

  let raw;
  try {
    raw = await geminiClient.generateJson({
      systemPrompt: buildVisionSystemPrompt(),
      userParts,
      temperature: 0.1,
    });
  } catch (err) {
    const code = err?.code || 'GEMINI_API_ERROR';
    // Log only error code (never API keys or image payloads)
    if (process.env.NODE_ENV !== 'test') {
      console.warn(`[ai:vision] Gemini Vision failed (${code})`);
    }
    if (code === 'GEMINI_KEY_MISSING') {
      return buildGracefulUnavailableResponse({
        reasonCode: 'api_key_missing',
        errorCode: 'GEMINI_KEY_MISSING',
        hasTextOrHint,
        fallbackBaseline,
        photoUrls,
        audioTranscript,
        locale,
      });
    }
    if (code === 'GEMINI_RATE_LIMIT') {
      return buildGracefulUnavailableResponse({
        reasonCode: 'rate_limited',
        errorCode: 'GEMINI_RATE_LIMIT',
        hasTextOrHint,
        fallbackBaseline,
        photoUrls,
        audioTranscript,
        locale,
      });
    }
    if (code === 'GEMINI_BAD_REQUEST') {
      throw new AppError(
        'The uploaded image could not be processed. Please upload a valid, clear JPG, PNG, or WebP image.',
        400
      );
    }
    return buildGracefulUnavailableResponse({
      reasonCode: 'error',
      errorCode: code,
      hasTextOrHint,
      fallbackBaseline,
      photoUrls,
      audioTranscript,
      locale,
    });
  }

  const parsed = visionOutputSchema.safeParse(raw);
  if (!parsed.success) {
    return buildGracefulUnavailableResponse({
      reasonCode: 'error',
      errorCode: 'VISION_SCHEMA_MISMATCH',
      hasTextOrHint,
      fallbackBaseline,
      photoUrls,
      audioTranscript,
      locale,
    });
  }

  const v = parsed.data;
  const preferUr = String(locale || '').toLowerCase().startsWith('ur');
  const confidenceNum = confidenceNumberFromLevel(v.confidenceLevel, v.confidence);
  const confidenceLevel = v.confidenceLevel || confidenceLevelFromNumber(confidenceNum);

  // Case 1: Unclear / blurry / dark image
  if (v.imageStatus === 'unclear') {
    const clarEn =
      v.clarificationNeeded ||
      'The image is too blurry, dark, or unclear to identify the equipment or issue. Please upload a clearer, well-lit close-up photo.';
    const clarUr =
      v.clarificationNeededUr ||
      'تصویر دھندلی یا غیر واضح ہونے کی وجہ سے آلہ یا خرابی پہچاننا ممکن نہیں۔ براہ کرم روشنی میں صاف اور قریب سے تصویر اپ لوڈ کریں۔';
    return buildClarificationPayload({
      visionStatus: 'unclear',
      detectedObject: v.detectedObject,
      visibleIssue: null,
      confidence: Math.min(confidenceNum, 0.4),
      confidenceLevel: 'low',
      clarificationEn: clarEn,
      clarificationUr: clarUr,
      titleEn: v.issueTitleEn || 'Clearer Photo Needed',
      titleUr: v.issueTitleUr || 'واضح تصویر درکار ہے',
      summaryEn: v.summaryEn || clarEn,
      summaryUr: v.summaryUr || clarUr,
      photoUrls,
      transcript: audioTranscript || null,
      locale,
      source: 'gemini_vision',
      imageAnalyzed: true,
    });
  }

  // Case 2: Unrelated object (e.g., laptop, selfie, food, document) or no matching Kaarigar trade
  if (v.imageStatus === 'unrelated' || !v.suggestedServiceCategory) {
    const objLabel = v.detectedObject || 'an item outside Kaarigar home services';
    const clarEn =
      v.clarificationNeeded ||
      `This photo appears to show ${objLabel}, which does not match Kaarigar home-service categories (Electrician, Plumber, AC Technician, Carpenter, Mechanic, Painter). Please upload a relevant photo of the home or vehicle issue.`;
    const clarUr =
      v.clarificationNeededUr ||
      `اس تصویر میں "${objLabel}" نظر آ رہا ہے جو کاریگر کی ہوم سروس کیٹیگریز (الیکٹریشن، پلمبر، اے سی، کارپینٹر، مکینک، پینٹر) سے مطابقت نہیں رکھتا۔ براہ کرم متعلقہ مسئلے کی واضح تصویر اپ لوڈ کریں۔`;
    return buildClarificationPayload({
      visionStatus: 'unrelated',
      detectedObject: v.detectedObject,
      visibleIssue: v.visibleIssue,
      confidence: confidenceNum,
      confidenceLevel,
      clarificationEn: clarEn,
      clarificationUr: clarUr,
      titleEn: v.issueTitleEn || `Not a Home-Service Issue (${objLabel})`,
      titleUr: v.issueTitleUr || 'یہ ہوم سروس کا مسئلہ نہیں لگتا',
      summaryEn: v.summaryEn || clarEn,
      summaryUr: v.summaryUr || clarUr,
      photoUrls,
      transcript: audioTranscript || null,
      locale,
      source: 'gemini_vision',
      imageAnalyzed: true,
    });
  }

  // Case 3: Relevant home-service photo
  const category = v.suggestedServiceCategory;
  const combinedForSafety = [
    cleanText,
    audioTranscript,
    ...cleanAnswers,
    v.detectedObject || '',
    v.visibleIssue || '',
    v.summaryEn || '',
  ]
    .filter(Boolean)
    .join('. ');

  const matchingFallback =
    fallbackBaseline && fallbackBaseline.category === category
      ? fallbackBaseline
      : null;
  const issueTitleEn =
    v.issueTitleEn ||
    (v.detectedObject
      ? `${v.detectedObject} — Visual Inspection`
      : matchingFallback?.issueTitleEn || 'Home Service Visual Inspection');
  const issueTitleUr =
    v.issueTitleUr || matchingFallback?.issueTitleUr || 'تصویری معائنہ';
  const summaryEn =
    v.summaryEn ||
    (v.visibleIssue
      ? `Detected ${v.detectedObject || 'equipment'}: ${v.visibleIssue}.`
      : `Detected ${v.detectedObject || 'equipment'}, with no clear physical damage visible in this photo.`);
  const summaryUr =
    v.summaryUr || matchingFallback?.summaryUr || summaryEn;

  const clarificationEn = v.clarificationNeeded || null;
  const clarificationUr = v.clarificationNeededUr || clarificationEn;
  const clamped = clampFairPrice(category, combinedForSafety);

  const visionResult = {
    ...(matchingFallback || {}),
    // Structured Vision fields
    detectedObject: v.detectedObject,
    visibleIssue: v.visibleIssue,
    confidence: confidenceNum,
    confidenceLevel,
    suggestedServiceCategory: category,
    clarificationNeeded: preferUr ? clarificationUr : clarificationEn,
    clarificationNeededEn: clarificationEn,
    clarificationNeededUr: clarificationUr,
    visionStatus: 'relevant',
    imageAnalyzed: true,
    isRelevant: true,
    // Compatible AI Diagnosis fields
    issueTitle: preferUr ? issueTitleUr : issueTitleEn,
    issueTitleEn,
    issueTitleUr,
    explanation: preferUr ? summaryUr : summaryEn,
    summaryEn,
    summaryUr,
    urduBrief: summaryUr,
    possibleCausesEn:
      v.possibleCausesEn.length > 0
        ? v.possibleCausesEn
        : matchingFallback?.possibleCausesEn || [],
    possibleCausesUr:
      v.possibleCausesUr.length > 0
        ? v.possibleCausesUr
        : matchingFallback?.possibleCausesUr || [],
    safeBasicChecksEn:
      v.safeBasicChecksEn.length > 0
        ? v.safeBasicChecksEn
        : matchingFallback?.safeBasicChecksEn || [],
    safeBasicChecksUr:
      v.safeBasicChecksUr.length > 0
        ? v.safeBasicChecksUr
        : matchingFallback?.safeBasicChecksUr || [],
    professionalTasksEn:
      v.professionalTasksEn.length > 0
        ? v.professionalTasksEn
        : matchingFallback?.professionalTasksEn || [],
    professionalTasksUr:
      v.professionalTasksUr.length > 0
        ? v.professionalTasksUr
        : matchingFallback?.professionalTasksUr || [],
    needsFollowUp: Boolean(clarificationEn),
    followUpQuestions: [],
    category,
    urgencySuggestion: v.urgencySuggestion || 'today',
    priceMin: clamped.priceMin,
    priceMax: clamped.priceMax,
    currency: 'PKR',
    transcript: audioTranscript || null,
    photoUrls,
    source: 'gemini_vision',
    usedFallback: false,
    fallbackNoticeEn: null,
    fallbackNoticeUr: null,
    locale: preferUr ? 'ur' : 'en',
  };

  return applySafetyOverride(visionResult, combinedForSafety);
}

module.exports = {
  analyzeDiagnosisImages,
  validateUploadedPhotos,
  confidenceLevelFromNumber,
};
