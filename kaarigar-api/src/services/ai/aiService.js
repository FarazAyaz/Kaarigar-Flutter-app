const crypto = require('node:crypto');
const { z } = require('zod');
const env = require('../../utils/env');
const prisma = require('../../utils/prisma');
const gemini = require('./geminiProvider');
const openai = require('./openaiProvider');
const fallback = require('./fallbackProvider');
const { clampFairPrice } = require('./fairPrice');
const {
  applySafetyOverride,
  buildRuleBasedDiagnosis,
} = require('./diagnosisEngine');
const {
  analyzeDiagnosisImages,
  confidenceLevelFromNumber,
} = require('./visionDiagnosis.service');

const VALID_CATEGORIES = ['electrician', 'plumber', 'ac', 'carpenter', 'mechanic', 'painter'];
const VALID_URGENCIES = ['now', 'today', 'scheduled'];

const DAILY_QUOTA = Number.parseInt(process.env.AI_DAILY_QUOTA_PER_USER || '40', 10) || 40;
const dailyUsage = new Map(); // key: `${userId}:${YYYY-MM-DD}` -> count

function checkAndIncrementQuota(userId) {
  if (!userId) return true;
  const day = new Date().toISOString().slice(0, 10);
  const key = `${userId}:${day}`;
  const current = dailyUsage.get(key) || 0;
  if (current >= DAILY_QUOTA) {
    return false;
  }
  dailyUsage.set(key, current + 1);
  return true;
}

function makeCacheKey(feature, payload) {
  const hash = crypto
    .createHash('sha256')
    .update(`${feature}:${JSON.stringify(payload)}`)
    .digest('hex');
  return `${feature}:${hash}`;
}

async function getCached(cacheKey) {
  try {
    const row = await prisma.aiCache.findUnique({ where: { key: cacheKey } });
    if (!row) return null;
    if (row.expiresAt && row.expiresAt.getTime() < Date.now()) {
      return null;
    }
    return row.payload && typeof row.payload === 'object' ? row.payload : null;
  } catch (_) {
    return null;
  }
}

async function setCached(cacheKey, feature, value, ttlMs = 24 * 60 * 60 * 1000) {
  try {
    const expiresAt = new Date(Date.now() + ttlMs);
    await prisma.aiCache.upsert({
      where: { key: cacheKey },
      create: {
        key: cacheKey,
        feature,
        payload: value,
        expiresAt,
      },
      update: {
        payload: value,
        expiresAt,
      },
    });
  } catch (_) {
    // Cache writes are best-effort
  }
}

const diagnoseSchema = z.object({
  issueTitleEn: z.string().min(3).max(160).optional(),
  issueTitleUr: z.string().min(3).max(200).optional(),
  issueTitle: z.string().min(3).max(160).optional(),
  summaryEn: z.string().min(5).max(500).optional(),
  summaryUr: z.string().min(5).max(500).optional(),
  explanation: z.string().min(5).max(500).optional(),
  urduBrief: z.string().max(400).optional(),
  possibleCausesEn: z.array(z.string().max(180)).max(6).optional().default([]),
  possibleCausesUr: z.array(z.string().max(220)).max(6).optional().default([]),
  safeBasicChecksEn: z.array(z.string().max(200)).max(5).optional().default([]),
  safeBasicChecksUr: z.array(z.string().max(240)).max(5).optional().default([]),
  professionalTasksEn: z.array(z.string().max(200)).max(5).optional().default([]),
  professionalTasksUr: z.array(z.string().max(240)).max(5).optional().default([]),
  needsFollowUp: z.boolean().optional().default(false),
  followUpQuestions: z
    .array(
      z.object({
        questionEn: z.string().max(220),
        questionUr: z.string().max(260),
        quickAnswersEn: z.array(z.string().max(60)).max(5).optional().default([]),
        quickAnswersUr: z.array(z.string().max(80)).max(5).optional().default([]),
      })
    )
    .max(2)
    .optional()
    .default([]),
  confidence: z.coerce.number().min(0.1).max(1).optional().default(0.75),
  category: z.enum(VALID_CATEGORIES),
  urgencySuggestion: z.enum(VALID_URGENCIES).optional().default('today'),
});

async function diagnoseProblem({
  text = '',
  answers = [],
  categoryHint = null,
  photoFiles = [],
  audioFile = null,
  locale = 'en',
  userId = null,
}) {
  const cleanText = (text || '').trim();
  const cleanAnswers = Array.isArray(answers)
    ? answers.map((a) => String(a || '').trim()).filter(Boolean)
    : [];
  const hasMedia = photoFiles.length > 0 || Boolean(audioFile);

  const providerMode = gemini.isConfigured()
    ? `gemini:${env.geminiModel}`
    : openai.isConfigured()
      ? 'openai'
      : 'fallback';
  const cacheKey = !hasMedia
    ? makeCacheKey('diagnose_v2', {
        text: cleanText.toLowerCase(),
        answers: cleanAnswers.map((a) => a.toLowerCase()),
        categoryHint: categoryHint || '',
        locale,
        providerMode,
      })
    : null;

  if (cacheKey) {
    const cached = await getCached(cacheKey);
    if (cached) {
      return { ...cached, cached: true };
    }
  }

  let audioTranscript = '';
  if (audioFile) {
    const tx = await transcribeAudio({
      filePath: audioFile.path,
      mimeType: audioFile.mimetype,
      locale,
      userId,
    });
    audioTranscript = tx.transcript || '';
  }

  const combinedText = [cleanText, audioTranscript, ...cleanAnswers]
    .filter(Boolean)
    .join('\n')
    .trim();

  // Always compute safe deterministic baseline first (guarantees complete bilingual fields & safety rules)
  const fallbackBaseline = buildRuleBasedDiagnosis({
    text: cleanText,
    answers: cleanAnswers,
    categoryHint,
    photoCount: photoFiles.length,
    audioTranscript,
    locale,
  });

  // When one or more images are uploaded, route directly through Gemini Vision
  // so the actual image is analyzed honestly without inventing objects or damage.
  if (photoFiles.length > 0) {
    const quotaAllowed = checkAndIncrementQuota(userId);
    const visionResult = await analyzeDiagnosisImages({
      photoFiles,
      cleanText,
      audioTranscript,
      cleanAnswers,
      categoryHint,
      locale,
      fallbackBaseline,
      quotaAllowed,
    });
    return { ...visionResult, cached: false };
  }

  const canUseGemini = gemini.isConfigured() && checkAndIncrementQuota(userId);
  const canUseOpenAi = !canUseGemini && openai.isConfigured() && checkAndIncrementQuota(userId);

  let result = null;
  let liveAiErrorCode = null;
  if (canUseGemini || canUseOpenAi) {
    try {
      const systemPrompt = [
        'You are Kaarigar AI Home-Service Troubleshooting Assistant for Pakistan (Urdu, Roman Urdu, and English).',
        'RULES:',
        '1. Present POSSIBLE causes cautiously — NEVER claim certainty or guarantee a diagnosis.',
        '2. NEVER instruct customers to open electrical panels, touch live wires, repair gas pipes/cylinders, or dismantle dangerous equipment.',
        '3. Distinguish safe basic checks from tasks requiring a qualified professional.',
        '4. NEVER invent worker availability, prices, or booking details.',
        '5. If the description is brief or unclear, set needsFollowUp=true and provide 1-2 simple bilingual follow-up questions.',
        'Return strict JSON with keys:',
        '{ "issueTitleEn": string, "issueTitleUr": string, "summaryEn": string, "summaryUr": string, "possibleCausesEn": string[], "possibleCausesUr": string[], "safeBasicChecksEn": string[], "safeBasicChecksUr": string[], "professionalTasksEn": string[], "professionalTasksUr": string[], "needsFollowUp": boolean, "followUpQuestions": [{ "questionEn": string, "questionUr": string, "quickAnswersEn": string[], "quickAnswersUr": string[] }], "confidence": number (0.1-1.0), "category": "electrician"|"plumber"|"ac"|"carpenter"|"mechanic"|"painter", "urgencySuggestion": "now"|"today"|"scheduled" }',
      ].join('\n');

      const promptBody = [
        `Locale: ${locale}`,
        categoryHint ? `Customer selected category: ${categoryHint}` : '',
        cleanText ? `Customer description: ${cleanText}` : '',
        audioTranscript ? `Voice transcript: ${audioTranscript}` : '',
        cleanAnswers.length > 0
          ? `Follow-up answers:\n${cleanAnswers.map((a, i) => `${i + 1}. ${a}`).join('\n')}`
          : '',
      ]
        .filter(Boolean)
        .join('\n');

      let raw = null;
      if (canUseGemini) {
        const parts = [{ text: promptBody }];
        for (const photo of photoFiles.slice(0, 3)) {
          parts.push(gemini.fileToInlinePart(photo.path, photo.mimetype));
        }
        raw = await gemini.generateJson({
          systemPrompt,
          userParts: parts,
          temperature: 0.2,
        });
      } else {
        raw = await openai.generateJson({
          systemPrompt,
          messages: [{ role: 'user', content: promptBody }],
          temperature: 0.2,
        });
      }

      const parsed = diagnoseSchema.safeParse(raw);
      if (parsed.success) {
        const d = parsed.data;
        const preferUr = String(locale || '').toLowerCase().startsWith('ur');
        const issueTitleEn = d.issueTitleEn || d.issueTitle || fallbackBaseline.issueTitleEn;
        const issueTitleUr = d.issueTitleUr || fallbackBaseline.issueTitleUr;
        const summaryEn = d.summaryEn || d.explanation || fallbackBaseline.summaryEn;
        const summaryUr = d.summaryUr || d.urduBrief || fallbackBaseline.summaryUr;
        const clamped = clampFairPrice(d.category, combinedText);

        result = applySafetyOverride(
          {
            ...fallbackBaseline,
            issueTitle: preferUr ? issueTitleUr : issueTitleEn,
            issueTitleEn,
            issueTitleUr,
            explanation: preferUr ? summaryUr : summaryEn,
            summaryEn,
            summaryUr,
            urduBrief: summaryUr,
            possibleCausesEn:
              d.possibleCausesEn.length > 0
                ? d.possibleCausesEn
                : fallbackBaseline.possibleCausesEn,
            possibleCausesUr:
              d.possibleCausesUr.length > 0
                ? d.possibleCausesUr
                : fallbackBaseline.possibleCausesUr,
            safeBasicChecksEn:
              d.safeBasicChecksEn.length > 0
                ? d.safeBasicChecksEn
                : fallbackBaseline.safeBasicChecksEn,
            safeBasicChecksUr:
              d.safeBasicChecksUr.length > 0
                ? d.safeBasicChecksUr
                : fallbackBaseline.safeBasicChecksUr,
            professionalTasksEn:
              d.professionalTasksEn.length > 0
                ? d.professionalTasksEn
                : fallbackBaseline.professionalTasksEn,
            professionalTasksUr:
              d.professionalTasksUr.length > 0
                ? d.professionalTasksUr
                : fallbackBaseline.professionalTasksUr,
            needsFollowUp: d.needsFollowUp,
            followUpQuestions:
              d.followUpQuestions.length > 0
                ? d.followUpQuestions
                : d.needsFollowUp
                  ? fallbackBaseline.followUpQuestions
                  : [],
            confidence: Number(d.confidence.toFixed(2)),
            category: d.category,
            urgencySuggestion: d.urgencySuggestion,
            priceMin: clamped.priceMin,
            priceMax: clamped.priceMax,
            currency: 'PKR',
            transcript: audioTranscript || null,
            photoUrls: photoFiles.map((f) => `/uploads/photos/${f.filename}`),
            source: 'ai',
            usedFallback: false,
            fallbackNoticeEn: null,
            fallbackNoticeUr: null,
            locale: preferUr ? 'ur' : 'en',
          },
          combinedText
        );
      }
    } catch (err) {
      liveAiErrorCode = err?.code || 'AI_PROVIDER_ERROR';
      if (process.env.NODE_ENV !== 'test') {
        console.warn(`[ai:diagnose] Live AI call failed (${liveAiErrorCode})`);
      }
      result = null;
    }
  }

  if (!result) {
    const attemptedLiveAi = canUseGemini || canUseOpenAi;
    result = {
      ...fallbackBaseline,
      transcript: audioTranscript || null,
      photoUrls: [],
      ...(attemptedLiveAi
        ? {
            fallbackNoticeEn:
              liveAiErrorCode === 'GEMINI_RATE_LIMIT'
                ? 'Live AI is temporarily busy (rate limit reached). Showing rule-based troubleshooting guidance instead.'
                : 'Live AI was temporarily unavailable. Showing rule-based troubleshooting guidance instead.',
            fallbackNoticeUr:
              liveAiErrorCode === 'GEMINI_RATE_LIMIT'
                ? 'لائیو AI عارضی طور پر مصروف ہے۔ فی الحال رول بیسڈ رہنمائی دکھائی جا رہی ہے۔'
                : 'لائیو AI فی الحال دستیاب نہیں ہو سکا، اس لیے رول بیسڈ رہنمائی دکھائی جا رہی ہے۔',
          }
        : {}),
    };
  }

  // Attach consistent vision/structured fields on text-only responses for a uniform contract
  result = {
    detectedObject: null,
    visibleIssue: null,
    confidenceLevel: confidenceLevelFromNumber(result.confidence),
    suggestedServiceCategory: result.category || null,
    clarificationNeeded: null,
    clarificationNeededEn: null,
    clarificationNeededUr: null,
    visionStatus: 'not_requested',
    imageAnalyzed: false,
    isRelevant: true,
    ...result,
  };

  // Cache successful live AI results (and offline fallback when no live provider is configured),
  // but never cache a temporary failure when a live provider key IS configured.
  const shouldCache =
    cacheKey && !(result.usedFallback && (canUseGemini || canUseOpenAi));
  if (shouldCache) {
    await setCached(cacheKey, 'diagnose', result);
  }
  return { ...result, cached: false };
}

async function transcribeAudio({
  filePath,
  mimeType,
  hintText = '',
  locale = 'ur-PK',
  userId = null,
}) {
  if (filePath && gemini.isConfigured() && checkAndIncrementQuota(userId)) {
    try {
      const raw = await gemini.generateJson({
        systemPrompt: [
          'Transcribe the audio clip accurately for Kaarigar (Pakistan home-services app).',
          'Speakers commonly use Pakistani Urdu, Roman Urdu, Punjabi, or mixed Urdu-English (e.g. "Mera AC cooling nahi kar raha G-10 mein").',
          'Preserve exact area codes (G-10, G-11, F-8, I-8, Saddar, Bahria Town, DHA) and numbers.',
          'Return strict JSON: { "transcript": string, "language": "en"|"ur" }',
        ].join('\n'),
        userParts: [
          { text: `Preferred locale hint: ${locale}. Transcribe this audio clip.` },
          gemini.fileToInlinePart(filePath, mimeType || 'audio/mp4'),
        ],
        temperature: 0.1,
      });
      if (raw && typeof raw.transcript === 'string' && raw.transcript.trim()) {
        return {
          transcript: raw.transcript.trim(),
          language: raw.language === 'ur' ? 'ur' : 'en',
          transcribed: true,
          requiresProviderKey: false,
          source: 'ai',
        };
      }
    } catch (_) {
      // Try OpenAI Whisper next
    }
  }

  if (filePath && openai.isConfigured() && checkAndIncrementQuota(userId)) {
    try {
      return await openai.transcribeAudioFile({
        filePath,
        mimeType,
        languageHint: locale,
      });
    } catch (_) {
      // Fallback below
    }
  }

  return fallback.transcribe({ hintText });
}

async function translateText({ text, from = 'auto', to = 'ur', userId = null }) {
  const clean = (text || '').trim();
  if (!clean) {
    return { translatedText: '', from, to, source: 'fallback', cached: false };
  }

  const cacheKey = makeCacheKey('translate', { text: clean, from, to });
  const cached = await getCached(cacheKey);
  if (cached) {
    return { ...cached, cached: true };
  }

  let result = null;
  if (gemini.isConfigured() && checkAndIncrementQuota(userId)) {
    try {
      const raw = await gemini.generateJson({
        systemPrompt:
          'Translate concisely between English, Roman Urdu, and Urdu for a home-services chat. Return strict JSON: { "translatedText": string }',
        userParts: [
          { text: `Translate from ${from} to ${to}:\n${clean}` },
        ],
        temperature: 0.1,
      });
      if (raw && typeof raw.translatedText === 'string' && raw.translatedText.trim()) {
        result = {
          translatedText: raw.translatedText.trim(),
          from,
          to,
          source: 'ai',
        };
      }
    } catch (_) {
      result = null;
    }
  }

  if (!result) {
    result = fallback.translate({ text: clean, from, to });
  }

  if (result.translatedText) {
    await setCached(cacheKey, 'translate', result, 7 * 24 * 60 * 60 * 1000);
  }
  return { ...result, cached: false };
}

const workerVoiceSchema = z.object({
  fullName: z.string().trim().min(2).max(80).nullable().optional(),
  name: z.string().trim().min(2).max(80).nullable().optional(),
  phone: z.string().trim().max(25).nullable().optional(),
  category: z.enum(VALID_CATEGORIES).nullable().optional(),
  experienceYears: z.coerce.number().int().min(0).max(50).nullable().optional(),
  city: z.string().trim().min(2).max(60).nullable().optional(),
  area: z.string().trim().min(2).max(80).nullable().optional(),
  workingHours: z.string().trim().max(120).nullable().optional(),
  rate: z.coerce.number().int().min(200).max(100000).nullable().optional(),
  skills: z.array(z.string().trim().min(2).max(50)).max(12).optional().default([]),
  bioEn: z.string().trim().max(500).optional().default(''),
  bioUr: z.string().trim().max(500).optional().default(''),
});

async function extractWorkerProfileFromVoice({
  transcript = '',
  answers = [],
  audioFile = null,
  locale = 'ur-PK',
  userId = null,
}) {
  let effectiveTranscript = (transcript || '').trim();
  let audioTranscribed = true;
  let audioNoticeEn = null;
  let audioNoticeUr = null;

  if (audioFile && !effectiveTranscript) {
    const tx = await transcribeAudio({
      filePath: audioFile.path,
      mimeType: audioFile.mimetype,
      locale,
      userId,
    });
    effectiveTranscript = (tx.transcript || '').trim();
    audioTranscribed = Boolean(tx.transcribed && effectiveTranscript);
    if (!audioTranscribed) {
      audioNoticeEn =
        'Uploaded audio could not be transcribed because no live AI provider key is configured on the server. Please use live voice dictation or type your details below.';
      audioNoticeUr =
        'آڈیو فائل ٹرانسکرائب نہیں ہو سکی کیونکہ سرور پر لائیو AI کلید موجود نہیں۔ براہ کرم براہِ راست مائیک سے بولیں یا نیچے لکھ دیں۔';
    }
  }

  const joined = [effectiveTranscript, ...(Array.isArray(answers) ? answers : [])]
    .filter(Boolean)
    .join('\n')
    .trim();

  // If audio upload produced no transcript and there is no text/answers, return honest incomplete state
  if (!joined) {
    const emptyBase = fallback.extractWorkerProfile({ transcript: '', answers: [] });
    return {
      ...emptyBase,
      transcript: '',
      audioTranscribed: false,
      fallbackNoticeEn: audioNoticeEn || emptyBase.fallbackNoticeEn,
      fallbackNoticeUr: audioNoticeUr || emptyBase.fallbackNoticeUr,
    };
  }

  const promptText = [
    'Extract a structured Kaarigar worker profile in Pakistan (any Pakistani city such as Peshawar, Islamabad, Rawalpindi, Lahore, Karachi, Multan, Faisalabad, Quetta, etc.) from spoken Urdu, Roman Urdu, English, or mixed Urdu-English.',
    'Do NOT invent missing details — set any field the worker did not mention to null (or [] for skills).',
    'Return ONLY strict JSON with these keys:',
    '{ "fullName": string|null, "phone": string|null, "category": "electrician"|"plumber"|"ac"|"carpenter"|"mechanic"|"painter"|null, "skills": string[], "experienceYears": int|null, "city": string|null, "area": string|null, "workingHours": string|null, "rate": int|null, "bioEn": string, "bioUr": string }',
  ].join('\n');

  const canUseGemini = gemini.isConfigured() && checkAndIncrementQuota(userId);
  const canUseOpenAi = !canUseGemini && openai.isConfigured() && checkAndIncrementQuota(userId);

  if (canUseGemini || canUseOpenAi) {
    try {
      const raw = canUseGemini
        ? await gemini.generateJson({
            systemPrompt: promptText,
            userParts: [{ text: joined }],
            temperature: 0.15,
          })
        : await openai.generateJson({
            systemPrompt: promptText,
            messages: [{ role: 'user', content: joined }],
            temperature: 0.15,
          });

      const parsed = workerVoiceSchema.safeParse(raw);
      if (parsed.success) {
        const d = parsed.data;
        const fallbackDraft = fallback.extractWorkerProfile({
          transcript: effectiveTranscript,
          answers,
        });
        const fullName = d.fullName || d.name || fallbackDraft.fullName || null;
        const phone = d.phone || fallbackDraft.phone || null;
        const city = d.city || fallbackDraft.city || null;
        const area = d.area || fallbackDraft.area || null;
        const category = d.category || fallbackDraft.category || null;
        const experienceYears =
          d.experienceYears ?? fallbackDraft.experienceYears ?? null;
        const workingHours = d.workingHours || fallbackDraft.workingHours || null;
        const skills =
          Array.isArray(d.skills) && d.skills.length > 0
            ? d.skills.filter(Boolean)
            : fallbackDraft.skills;
        const rateExtracted = Boolean(d.rate || fallbackDraft.rateExtracted);
        const followUps = fallback.buildMissingFieldsAndFollowUps({
          fullName,
          category,
          skills,
          skillsExtracted: skills.length > 0,
          experienceYears,
          city,
          area,
          workingHours,
        });

        return {
          fullName,
          name: fullName,
          phone,
          category,
          experienceYears,
          city,
          area,
          workingHours,
          rate: d.rate || fallbackDraft.rate || 1000,
          rateExtracted,
          skills,
          suggestedSkills: fallbackDraft.suggestedSkills,
          bioEn: d.bioEn || fallbackDraft.bioEn,
          bioUr: d.bioUr || fallbackDraft.bioUr,
          ...followUps,
          transcript: joined,
          audioTranscribed,
          source: 'ai',
          usedFallback: false,
          fallbackNoticeEn: null,
          fallbackNoticeUr: null,
        };
      }
    } catch (_) {
      // Fall back gracefully below
    }
  }

  return {
    ...fallback.extractWorkerProfile({ transcript: effectiveTranscript, answers }),
    transcript: joined,
    audioTranscribed,
  };
}

async function getOrRefreshWorkerReviewSummary(workerId, { forceRefresh = false } = {}) {
  const worker = await prisma.workerProfile.findUnique({
    where: { id: workerId },
    include: {
      user: { select: { name: true } },
      reviews: {
        where: { isHidden: false },
        orderBy: { createdAt: 'desc' },
        take: 30,
        select: {
          rating: true,
          comment: true,
          tags: true,
          qualityRating: true,
          punctualityRating: true,
          priceRating: true,
          behaviourRating: true,
        },
      },
    },
  });

  if (!worker) return null;

  const isFresh =
    !forceRefresh &&
    worker.aiReviewSummary &&
    worker.aiReviewSummaryAt &&
    Date.now() - new Date(worker.aiReviewSummaryAt).getTime() < 24 * 60 * 60 * 1000;

  if (isFresh) {
    return {
      summary: worker.aiReviewSummary,
      reviewCount: worker.reviews.length,
      updatedAt: worker.aiReviewSummaryAt,
      source: 'cache',
    };
  }

  let result = null;
  if (worker.reviews.length > 0 && gemini.isConfigured()) {
    try {
      const reviewLines = worker.reviews
        .slice(0, 15)
        .map((r, i) => `${i + 1}. (${r.rating}★) ${r.comment}`)
        .join('\n');
      const raw = await gemini.generateJson({
        systemPrompt:
          'Summarize these verified home-service worker reviews in 2 concise, honest sentences for neighbours. Return strict JSON: { "summary": string, "highlights": string[] }',
        userParts: [
          {
            text: `Worker: ${worker.user.name} (${worker.category})\nReviews:\n${reviewLines}`,
          },
        ],
      });
      if (raw && typeof raw.summary === 'string' && raw.summary.trim().length > 10) {
        result = {
          summary: raw.summary.trim().slice(0, 420),
          highlights: Array.isArray(raw.highlights) ? raw.highlights.slice(0, 4) : [],
          source: 'ai',
        };
      }
    } catch (_) {
      result = null;
    }
  }

  if (!result) {
    result = fallback.summarizeReviews({
      workerName: worker.user.name,
      category: worker.category,
      reviews: worker.reviews,
    });
  }

  const now = new Date();
  await prisma.workerProfile.update({
    where: { id: worker.id },
    data: {
      aiReviewSummary: result.summary,
      aiReviewSummaryAt: now,
    },
  });

  return {
    summary: result.summary,
    highlights: result.highlights || [],
    reviewCount: worker.reviews.length,
    updatedAt: now.toISOString(),
    source: result.source,
  };
}

async function getWorkerJobLine(workerId, { userId = null } = {}) {
  const worker = await prisma.workerProfile.findUnique({
    where: { id: workerId },
    include: {
      user: { select: { name: true } },
      bookings: {
        where: { status: 'completed' },
        orderBy: { completedAt: 'desc' },
        take: 10,
        select: { description: true, address: true },
      },
    },
  });
  if (!worker) return null;

  const cacheKey = makeCacheKey('worker_job_line', {
    workerId: worker.id,
    jobsCompleted: worker.jobsCompleted,
    sampleCount: worker.bookings.length,
  });
  const cached = await getCached(cacheKey);
  if (cached) return { ...cached, cached: true };

  let result = null;
  if (worker.bookings.length > 0 && gemini.isConfigured() && checkAndIncrementQuota(userId)) {
    try {
      const sample = worker.bookings.map((b) => `- ${b.description}`).join('\n');
      const raw = await gemini.generateJson({
        systemPrompt:
          'Write ONE short chip-sized insight (max 52 chars) summarizing a worker’s real past jobs (e.g. "Fixed 14 fan & UPS faults near G-10"). Never invent numbers higher than jobsCompleted. Return JSON: { "line": string }',
        userParts: [
          {
            text: `Trade: ${worker.category}, Area: ${worker.area}, jobsCompleted: ${worker.jobsCompleted}\nRecent real jobs:\n${sample}`,
          },
        ],
      });
      if (raw && typeof raw.line === 'string' && raw.line.trim().length > 4) {
        result = { line: raw.line.trim().slice(0, 72), source: 'ai' };
      }
    } catch (_) {
      result = null;
    }
  }

  if (!result) {
    result = fallback.workerJobLine({
      category: worker.category,
      jobsCompleted: worker.jobsCompleted,
      area: worker.area,
      skills: worker.skills,
    });
  }

  await setCached(cacheKey, 'worker_job_line', result);
  return { ...result, cached: false };
}

async function analyzeReviewSubmission({
  comment,
  rating,
  voiceTranscript = '',
  recentBurstCount = 0,
}) {
  // Always run deterministic safety checks first so abusive words or bursts never slip through
  const det = fallback.analyzeReview({
    comment,
    rating,
    voiceTranscript,
    recentBurstCount,
  });

  if (det.flags.length > 0 || !gemini.isConfigured()) {
    return det;
  }

  try {
    const raw = await gemini.generateJson({
      systemPrompt:
        'Check a home-service review (English/Urdu/Roman-Urdu) for abusive language or spam. Return JSON: { "sentiment": "positive"|"neutral"|"negative", "isAbusive": boolean, "isFakeSpam": boolean, "reason": string|null }',
      userParts: [{ text: `Rating: ${rating}/5\nText: ${comment}\nVoice: ${voiceTranscript}` }],
      temperature: 0.1,
    });
    const flags = [];
    if (raw?.isAbusive) {
      flags.push({
        type: 'abusive_voice',
        severity: 'high',
        reason: raw.reason || 'AI detected abusive language in review.',
      });
    }
    if (raw?.isFakeSpam) {
      flags.push({
        type: 'fake_review',
        severity: 'medium',
        reason: raw.reason || 'AI detected suspicious spam pattern.',
      });
    }
    return {
      sentiment: ['positive', 'neutral', 'negative'].includes(raw?.sentiment)
        ? raw.sentiment
        : det.sentiment,
      flags,
      source: 'ai',
    };
  } catch (_) {
    return det;
  }
}

module.exports = {
  diagnoseProblem,
  transcribeAudio,
  translateText,
  extractWorkerProfileFromVoice,
  getOrRefreshWorkerReviewSummary,
  getWorkerJobLine,
  analyzeReviewSubmission,
};
