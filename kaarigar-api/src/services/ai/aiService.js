const crypto = require('node:crypto');
const { z } = require('zod');
const prisma = require('../../utils/prisma');
const gemini = require('./geminiProvider');
const fallback = require('./fallbackProvider');
const { clampFairPrice } = require('./fairPrice');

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
  issueTitle: z.string().min(3).max(160),
  explanation: z.string().min(5).max(500),
  urduBrief: z.string().max(400).optional(),
  confidence: z.coerce.number().min(0.1).max(1),
  category: z.enum(VALID_CATEGORIES),
  urgencySuggestion: z.enum(VALID_URGENCIES).optional().default('today'),
  priceMin: z.coerce.number().optional(),
  priceMax: z.coerce.number().optional(),
});

async function diagnoseProblem({
  text = '',
  photoFiles = [],
  audioFile = null,
  locale = 'en',
  userId = null,
}) {
  const cleanText = (text || '').trim();
  const hasMedia = photoFiles.length > 0 || Boolean(audioFile);

  // Cache text-only diagnoses aggressively to preserve Gemini free-tier quota
  const cacheKey = !hasMedia
    ? makeCacheKey('diagnose', { text: cleanText.toLowerCase(), locale })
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
      userId,
    });
    audioTranscript = tx.transcript || '';
  }

  let result = null;
  if (gemini.isConfigured() && checkAndIncrementQuota(userId)) {
    try {
      const parts = [
        {
          text: [
            `Locale: ${locale}`,
            cleanText ? `Customer description: ${cleanText}` : '',
            audioTranscript ? `Voice transcript: ${audioTranscript}` : '',
            'Analyze the home-repair issue for Islamabad/Rawalpindi, Pakistan.',
          ]
            .filter(Boolean)
            .join('\n'),
        },
      ];

      for (const photo of photoFiles.slice(0, 3)) {
        parts.push(gemini.fileToInlinePart(photo.path, photo.mimetype));
      }

      const raw = await gemini.generateJson({
        systemPrompt: [
          'You are Kaarigar AI home-service diagnostician for Islamabad & Rawalpindi, Pakistan.',
          'Return strict JSON with keys:',
          '{ "issueTitle": string, "explanation": string, "urduBrief": string (1 short Urdu sentence), "confidence": number (0.1-1.0), "category": "electrician"|"plumber"|"ac"|"carpenter"|"mechanic"|"painter", "urgencySuggestion": "now"|"today"|"scheduled", "priceMin": integer PKR, "priceMax": integer PKR }',
        ].join('\n'),
        userParts: parts,
      });

      const parsed = diagnoseSchema.safeParse(raw);
      if (parsed.success) {
        const clamped = clampFairPrice(
          parsed.data.category,
          `${cleanText} ${parsed.data.issueTitle}`,
          parsed.data.priceMin,
          parsed.data.priceMax
        );
        result = {
          issueTitle: parsed.data.issueTitle,
          explanation: parsed.data.explanation,
          urduBrief:
            parsed.data.urduBrief ||
            fallback.diagnose({ text: cleanText, locale: 'ur' }).urduBrief,
          confidence: Number(parsed.data.confidence.toFixed(2)),
          category: parsed.data.category,
          urgencySuggestion: parsed.data.urgencySuggestion,
          priceMin: clamped.priceMin,
          priceMax: clamped.priceMax,
          currency: 'PKR',
          transcript: audioTranscript || null,
          photoUrls: photoFiles.map((f) => `/uploads/photos/${f.filename}`),
          source: 'ai',
        };
      }
    } catch (_) {
      result = null;
    }
  }

  if (!result) {
    result = {
      ...fallback.diagnose({
        text: cleanText,
        photoCount: photoFiles.length,
        audioTranscript,
        locale,
      }),
      transcript: audioTranscript || null,
      photoUrls: photoFiles.map((f) => `/uploads/photos/${f.filename}`),
    };
  }

  if (cacheKey) {
    await setCached(cacheKey, 'diagnose', result);
  }
  return { ...result, cached: false };
}

async function transcribeAudio({ filePath, mimeType, hintText = '', userId = null }) {
  if (filePath && gemini.isConfigured() && checkAndIncrementQuota(userId)) {
    try {
      const raw = await gemini.generateJson({
        systemPrompt:
          'Transcribe the audio clip accurately. It may be Urdu, Roman Urdu, Punjabi, or English. Return strict JSON: { "transcript": string, "language": "en"|"ur" }',
        userParts: [
          { text: 'Transcribe this audio clip.' },
          gemini.fileToInlinePart(filePath, mimeType || 'audio/mp4'),
        ],
        temperature: 0.1,
      });
      if (raw && typeof raw.transcript === 'string' && raw.transcript.trim()) {
        return {
          transcript: raw.transcript.trim(),
          language: raw.language === 'ur' ? 'ur' : 'en',
          source: 'ai',
        };
      }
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
  name: z.string().nullable().optional(),
  category: z.enum(VALID_CATEGORIES),
  experienceYears: z.coerce.number().int().min(0).max(50).optional().default(3),
  area: z.string().min(2).max(80).optional().default('G-10'),
  rate: z.coerce.number().int().min(300).max(50000).optional().default(1000),
  skills: z.array(z.string()).min(1).max(8).optional(),
  bioEn: z.string().min(5).max(400),
  bioUr: z.string().min(5).max(400),
});

async function extractWorkerProfileFromVoice({
  transcript = '',
  answers = [],
  audioFile = null,
  userId = null,
}) {
  let effectiveTranscript = (transcript || '').trim();
  if (audioFile && !effectiveTranscript) {
    const tx = await transcribeAudio({
      filePath: audioFile.path,
      mimeType: audioFile.mimetype,
      userId,
    });
    effectiveTranscript = tx.transcript || '';
  }

  const joined = [effectiveTranscript, ...(Array.isArray(answers) ? answers : [])]
    .filter(Boolean)
    .join('\n')
    .trim();

  if (gemini.isConfigured() && joined && checkAndIncrementQuota(userId)) {
    try {
      const raw = await gemini.generateJson({
        systemPrompt: [
          'Extract a Kaarigar worker profile in Islamabad/Rawalpindi from spoken Urdu/Roman-Urdu/English answers.',
          'Return strict JSON: { "name": string|null, "category": "electrician"|"plumber"|"ac"|"carpenter"|"mechanic"|"painter", "experienceYears": int, "area": string, "rate": int PKR, "skills": string[], "bioEn": string, "bioUr": string }',
        ].join('\n'),
        userParts: [{ text: joined }],
      });
      const parsed = workerVoiceSchema.safeParse(raw);
      if (parsed.success) {
        return {
          ...parsed.data,
          skills: parsed.data.skills?.length ? parsed.data.skills : ['General Repair'],
          transcript: joined,
          source: 'ai',
        };
      }
    } catch (_) {
      // Fallback below
    }
  }

  return {
    ...fallback.extractWorkerProfile({ transcript: effectiveTranscript, answers }),
    transcript: joined,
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
