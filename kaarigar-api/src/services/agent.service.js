const { z } = require('zod');
const env = require('../utils/env');

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const KNOWN_AREAS = [
  { canonical: 'G-10', patterns: [/\bg[-\s]?10\b/i, /جی[\s-]?10/, /جی[\s-]?دس/] },
  { canonical: 'F-8', patterns: [/\bf[-\s]?8\b/i, /ایف[\s-]?8/, /ایف[\s-]?آٹھ/] },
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

const EXTRA_ISLAMABAD_SECTOR_REGEX = /\b([efghi])[-\s]?(\d{1,2})\b/i;

const llmOutputSchema = z.object({
  category: z.string().nullable().optional(),
  area: z.string().nullable().optional(),
  date: z.string().nullable().optional(),
  description: z.string().nullable().optional(),
  intent: z.enum(['book', 'search', 'diagnose']).optional(),
  confidence: z.number().min(0).max(1).optional(),
  replyText: z.string().nullable().optional(),
});

function isUrduLocale(locale) {
  return typeof locale === 'string' && locale.toLowerCase().startsWith('ur');
}

function normalizeCategory(raw) {
  if (!raw || typeof raw !== 'string') return null;
  const cleaned = raw.trim().toLowerCase();
  if (VALID_CATEGORIES.includes(cleaned)) return cleaned;
  if (/\bac\b|air\s*condition|inverter\s*ac|split\s*ac|cooling|gas\s*refill|اے\s*سی/.test(cleaned)) {
    return 'ac';
  }
  if (/mechan|car|bike|engine|brake|clutch|tyre|tire|گاڑی|بائیک|مکینک/.test(cleaned)) {
    return 'mechanic';
  }
  if (/electri|bijli|wiring|ups|breaker|fan|بجلی|الیکٹریشن/.test(cleaned)) {
    return 'electrician';
  }
  if (/plumb|pipe|leak|tap|motor|tank|geyser|پلمبر|نل|پائپ|پانی/.test(cleaned)) {
    return 'plumber';
  }
  if (/carpent|wood|door|cabinet|furniture|wardrobe|بڑھئی|کارپینٹر|لکڑی|دروازہ/.test(cleaned)) {
    return 'carpenter';
  }
  if (/paint|wall|distemper|polish|colour|color|پینٹر|رنگ|دیوار/.test(cleaned)) {
    return 'painter';
  }
  return null;
}

function inferIntent(text, { category, date }) {
  const lower = (text || '').toLowerCase();
  if (/(diagnose|what.?s wrong|broken|not working|making noise|leaking|spark|kharab|masla|خراب|مسئلہ)/i.test(lower)) {
    return 'diagnose';
  }
  if (date || /(book|bula|schedule|send|chahiye|بلا|بک)/i.test(lower)) {
    return 'book';
  }
  return category ? 'search' : 'diagnose';
}

function normalizeArea(raw) {
  if (!raw || typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!trimmed) return null;

  for (const area of KNOWN_AREAS) {
    if (area.canonical.toLowerCase() === trimmed.toLowerCase()) {
      return area.canonical;
    }
    if (area.patterns.some((p) => p.test(trimmed))) {
      return area.canonical;
    }
  }

  const sectorMatch = trimmed.match(EXTRA_ISLAMABAD_SECTOR_REGEX);
  if (sectorMatch) {
    return `${sectorMatch[1].toUpperCase()}-${sectorMatch[2]}`;
  }

  if (/islamabad|rawalpindi|pindi|chaklala|pwd|gulberg/i.test(trimmed)) {
    return trimmed.slice(0, 60);
  }

  return trimmed.length <= 40 ? trimmed : null;
}

function normalizeDate(raw) {
  if (!raw || typeof raw !== 'string') return null;
  const parsed = new Date(raw.trim());
  if (Number.isNaN(parsed.getTime())) return null;

  // Ensure the returned date is in the future (or nudge by 1 day if today's time passed).
  const now = new Date();
  if (parsed.getTime() <= now.getTime() + 5 * 60 * 1000) {
    return null;
  }
  return parsed.toISOString();
}

function buildReplyText({ category, area, date, confidence, locale }) {
  const urdu = isUrduLocale(locale);
  const categoryLabelsUrdu = {
    electrician: 'الیکٹریشن',
    plumber: 'پلمبر',
    ac: 'اے سی ٹیکنیشن',
    carpenter: 'کارپینٹر',
    mechanic: 'مکینک',
    painter: 'پینٹر',
  };

  if (confidence < 0.55 || (!category && !area)) {
    return urdu
      ? 'مجھے آپ کی درخواست پوری طرح سمجھ نہیں آئی۔ براہ کرم تفصیلات چیک کریں یا دوبارہ بولیں۔'
      : 'I was not completely sure about your request. Please review the details or try speaking again.';
  }

  const formattedDate = date
    ? new Date(date).toLocaleString('en-US', {
        weekday: 'short',
        month: 'short',
        day: 'numeric',
        hour: 'numeric',
        minute: '2-digit',
        timeZone: 'Asia/Karachi',
      })
    : null;

  if (urdu) {
    const catText = category ? categoryLabelsUrdu[category] || category : 'کاریگر';
    const areaText = area ? ` ${area} میں` : '';
    const dateText = formattedDate ? ` (${formattedDate} کے لیے)` : '';
    return `جی بالکل، میں نے${areaText} ${catText}${dateText} کے لیے تفصیلات تیار کر لی ہیں۔ براہ کرم تصدیق کریں۔`;
  }

  const parts = [];
  parts.push(category ? `Got it! Looking for a verified ${category}` : 'Got it! Looking for a verified Kaarigar');
  if (area) parts.push(`in ${area}`);
  if (formattedDate) parts.push(`for ${formattedDate}`);
  return `${parts.join(' ')}. Please confirm to continue.`;
}

function buildSystemPrompt(nowIso, locale) {
  const preferUrdu = isUrduLocale(locale);
  return [
    'You are the Kaarigar voice booking parser for Islamabad & Rawalpindi, Pakistan.',
    `Current reference datetime (UTC): ${nowIso}. Local timezone is PKT (UTC+05:00).`,
    'The user may speak in English, Urdu script, or Roman Urdu (e.g. "kal subah 11 baje G-10 mein bijli wala chahiye").',
    'Extract a strict JSON object with these exact keys:',
    '{',
    '  "category": "electrician" | "plumber" | "ac" | "carpenter" | "mechanic" | "painter" | null,',
    '  "intent": "book" | "search" | "diagnose",',
    '  "area": string | null (prefer canonical areas: "G-10", "F-8", "Saddar", "Bahria Town", "Satellite Town", "DHA", or Islamabad sector like "F-10"),',
    '  "date": ISO-8601 datetime string in the future (with +05:00 or Z) | null,',
    '  "description": concise clean summary of the requested home-service job | null,',
    '  "confidence": number between 0.0 and 1.0 (use < 0.6 if vague, ambiguous, or missing key info),',
    `  "replyText": short friendly 1-sentence confirmation in ${preferUrdu ? 'Urdu' : 'English'}`,
    '}',
    'Return ONLY valid JSON with no markdown fences or extra text.',
  ].join('\n');
}

function extractJsonObject(text) {
  if (!text || typeof text !== 'string') return null;
  const trimmed = text.trim();
  const fenced = trimmed.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/i, '');
  try {
    return JSON.parse(fenced);
  } catch (_) {
    const start = fenced.indexOf('{');
    const end = fenced.lastIndexOf('}');
    if (start !== -1 && end > start) {
      try {
        return JSON.parse(fenced.slice(start, end + 1));
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}

async function callGemini({ transcript, locale, nowIso }) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    env.geminiModel
  )}:generateContent?key=${encodeURIComponent(env.geminiApiKey)}`;

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), env.llmTimeoutMs);

  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      signal: controller.signal,
      body: JSON.stringify({
        systemInstruction: {
          parts: [{ text: buildSystemPrompt(nowIso, locale) }],
        },
        contents: [
          {
            role: 'user',
            parts: [{ text: `Locale: ${locale}\nTranscript: ${transcript}` }],
          },
        ],
        generationConfig: {
          temperature: 0.1,
          responseMimeType: 'application/json',
        },
      }),
    });

    if (!response.ok) {
      throw new Error(`Gemini API HTTP ${response.status}`);
    }

    const payload = await response.json();
    const rawText =
      payload?.candidates?.[0]?.content?.parts
        ?.map((p) => p?.text || '')
        .join('') || '';
    const json = extractJsonObject(rawText);
    if (!json) throw new Error('Gemini returned non-JSON output');
    return { parsed: json, source: 'gemini' };
  } finally {
    clearTimeout(timer);
  }
}

async function callOpenAi({ transcript, locale, nowIso }) {
  const baseUrl = env.openaiBaseUrl.replace(/\/+$/, '');
  const url = `${baseUrl}/chat/completions`;

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), env.llmTimeoutMs);

  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${env.openaiApiKey}`,
      },
      signal: controller.signal,
      body: JSON.stringify({
        model: env.openaiModel,
        temperature: 0.1,
        response_format: { type: 'json_object' },
        messages: [
          { role: 'system', content: buildSystemPrompt(nowIso, locale) },
          {
            role: 'user',
            content: `Locale: ${locale}\nTranscript: ${transcript}`,
          },
        ],
      }),
    });

    if (!response.ok) {
      throw new Error(`OpenAI API HTTP ${response.status}`);
    }

    const payload = await response.json();
    const rawText = payload?.choices?.[0]?.message?.content || '';
    const json = extractJsonObject(rawText);
    if (!json) throw new Error('OpenAI returned non-JSON output');
    return { parsed: json, source: 'openai' };
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Bilingual English + Urdu / Roman-Urdu fallback parser when no external LLM
 * key is configured or if the upstream LLM request times out.
 */
function fallbackParseTranscript({ transcript, locale, timezoneOffsetMinutes }) {
  const text = transcript.trim();
  const lower = text.toLowerCase();

  // 1. Category detection (English + Roman Urdu + Urdu script — 6 trades)
  let category = null;
  if (
    /\b(ac|air\s*condition\w*|split\s*ac|inverter\s*ac|compressor|cooling|gas\s*refill|thanda)\b/i.test(
      lower
    ) ||
    /(اے\s*سی|ٹھنڈا|کولنگ)/.test(text)
  ) {
    category = 'ac';
  } else if (
    /\b(mechanic|car|bike|engine|brake|clutch|battery|radiator|tyre|tire|puncture|gaari|gadi)\b/i.test(
      lower
    ) ||
    /(مکینک|گاڑی|بائیک|انجن|بریک)/.test(text)
  ) {
    category = 'mechanic';
  } else if (
    /\b(electrician|electrical|wiring|ups|inverter|breaker|switch|socket|fan|light|short circuit|bijli|bijli\s*wala)\b/i.test(
      lower
    ) ||
    /(الیکٹریشن|بجلی|تار|یو\s*پی\s*ایس|پنکھا|سوئچ)/.test(text)
  ) {
    category = 'electrician';
  } else if (
    /\b(plumber|plumbing|pipe|leak|leaking|tap|faucet|water\s*motor|tank|geyser|drain|sink|washroom|nal|nalka|paani|pani)\b/i.test(
      lower
    ) ||
    /(پلمبر|پائپ|نل|پانی|ٹینکی|لیک|گیزر|موٹر)/.test(text)
  ) {
    category = 'plumber';
  } else if (
    /\b(carpenter|carpentry|wood|wooden|door|lock|hinge|cabinet|cupboard|wardrobe|furniture|table|chair|bed|lakri|darwaza)\b/i.test(
      lower
    ) ||
    /(کارپینٹر|بڑھئی|لکڑی|دروازہ|الماری|فرنیچر)/.test(text)
  ) {
    category = 'carpenter';
  } else if (
    /\b(painter|paint|painting|wall|ceiling|distemper|polish|whitewash|rang|deewar|diwar)\b/i.test(
      lower
    ) ||
    /(پینٹر|رنگ|پینٹ|دیوار|پالش)/.test(text)
  ) {
    category = 'painter';
  }

  // 2. Area detection
  let area = null;
  for (const candidate of KNOWN_AREAS) {
    if (candidate.patterns.some((p) => p.test(text))) {
      area = candidate.canonical;
      break;
    }
  }
  if (!area) {
    const sectorMatch = text.match(EXTRA_ISLAMABAD_SECTOR_REGEX);
    if (sectorMatch) {
      area = `${sectorMatch[1].toUpperCase()}-${sectorMatch[2]}`;
    }
  }

  // 3. Date & time extraction (today / tomorrow / kal / parso / weekday + hour)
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
  const timeMatch =
    lower.match(/(?<!-)\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|baje|bje)\b/) ||
    text.match(/(?<!-)\b(\d{1,2})(?::(\d{2}))?\s*(بجے)/) ||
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

  let dateIso = null;
  if (dayOffset !== null || hour !== null) {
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
      dateIso = targetUtc.toISOString();
    } else if (dayOffset === 0) {
      // Today's requested slot already passed -> shift to tomorrow at same time.
      const tomorrowUtc = new Date(targetUtc.getTime() + 24 * 60 * 60 * 1000);
      dateIso = tomorrowUtc.toISOString();
    }
  }

  // 4. Confidence score based on extracted structured slots
  let confidence = 0.25;
  if (category) confidence += 0.4;
  if (area) confidence += 0.2;
  if (dateIso) confidence += 0.1;
  if (text.length >= 18) confidence += 0.05;
  confidence = Math.min(0.95, Number(confidence.toFixed(2)));

  const description = text.length >= 6 ? text : null;

  return {
    parsed: {
      category,
      area,
      date: dateIso,
      description,
      confidence,
      replyText: buildReplyText({
        category,
        area,
        date: dateIso,
        confidence,
        locale,
      }),
    },
    source: 'fallback',
  };
}

async function parseVoiceBookingIntent({
  transcript,
  locale = 'en-US',
  timezoneOffsetMinutes = 300,
}) {
  const nowIso = new Date().toISOString();

  let rawResult = null;

  if (env.geminiApiKey) {
    try {
      rawResult = await callGemini({ transcript, locale, nowIso });
    } catch (err) {
      if (env.nodeEnv !== 'test') {
        // eslint-disable-next-line no-console
        console.warn('[agent.service] Gemini parse failed, falling back:', err.message);
      }
    }
  }

  if (!rawResult && env.openaiApiKey) {
    try {
      rawResult = await callOpenAi({ transcript, locale, nowIso });
    } catch (err) {
      if (env.nodeEnv !== 'test') {
        // eslint-disable-next-line no-console
        console.warn('[agent.service] OpenAI parse failed, falling back:', err.message);
      }
    }
  }

  if (!rawResult) {
    rawResult = fallbackParseTranscript({
      transcript,
      locale,
      timezoneOffsetMinutes,
    });
  }

  const validated = llmOutputSchema.safeParse(rawResult.parsed);
  const data = validated.success ? validated.data : {};

  const category = normalizeCategory(data.category);
  const area = normalizeArea(data.area);
  const date = normalizeDate(data.date);
  const description =
    typeof data.description === 'string' && data.description.trim().length > 0
      ? data.description.trim().slice(0, 500)
      : transcript.trim().slice(0, 500);

  let confidence =
    typeof data.confidence === 'number' && !Number.isNaN(data.confidence)
      ? Math.max(0, Math.min(1, Number(data.confidence.toFixed(2))))
      : category && area
        ? 0.85
        : category
          ? 0.68
          : 0.35;

  // Keep confidence honest if LLM returned empty category & area.
  if (!category && !area && confidence > 0.5) {
    confidence = 0.4;
  }

  const replyText =
    typeof data.replyText === 'string' && data.replyText.trim().length > 0
      ? data.replyText.trim().slice(0, 300)
      : buildReplyText({ category, area, date, confidence, locale });

  const intent = data.intent || inferIntent(transcript, { category, date });

  return {
    category,
    area,
    date,
    description,
    intent,
    confidence,
    lowConfidence: confidence < 0.65 || (!category && !area),
    replyText,
    transcript: transcript.trim(),
    locale,
    source: rawResult.source,
  };
}

module.exports = {
  parseVoiceBookingIntent,
  fallbackParseTranscript,
};
