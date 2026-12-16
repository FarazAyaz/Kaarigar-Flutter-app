const fs = require('node:fs');
const env = require('../../utils/env');

const GEMINI_TIMEOUT_MS = env.llmTimeoutMs || 12000;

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

function fileToInlinePart(filePath, mimeType) {
  const bytes = fs.readFileSync(filePath);
  return {
    inlineData: {
      mimeType: mimeType || 'application/octet-stream',
      data: bytes.toString('base64'),
    },
  };
}

function isConfigured() {
  return env.isRealSecret(env.geminiApiKey);
}

/**
 * Calls Google Gemini REST API for strict JSON output.
 * Supports either single-turn `userParts` or multi-turn `contents` array.
 */
async function generateJson({
  systemPrompt,
  userParts,
  contents,
  temperature = 0.2,
}) {
  if (!isConfigured()) {
    throw new Error('GEMINI_API_KEY is not configured');
  }

  const model = env.geminiModel || 'gemini-2.0-flash';
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    model
  )}:generateContent?key=${encodeURIComponent(env.geminiApiKey)}`;

  const resolvedContents =
    Array.isArray(contents) && contents.length > 0
      ? contents
      : [
          {
            role: 'user',
            parts: userParts || [],
          },
        ];

  const payloadBody = JSON.stringify({
    systemInstruction: systemPrompt
      ? { parts: [{ text: systemPrompt }] }
      : undefined,
    contents: resolvedContents,
    generationConfig: {
      temperature,
      responseMimeType: 'application/json',
    },
  });

  let lastError = null;
  // Attempt once + retry once on 5xx / timeout
  for (let attempt = 1; attempt <= 2; attempt += 1) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), GEMINI_TIMEOUT_MS);

    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        signal: controller.signal,
        body: payloadBody,
      });

      if (response.status === 429) {
        throw new Error('Gemini API quota exhausted (HTTP 429)');
      }

      if (response.status >= 500 && attempt === 1) {
        lastError = new Error(`Gemini API HTTP ${response.status}`);
        continue;
      }

      if (!response.ok) {
        throw new Error(`Gemini API HTTP ${response.status}`);
      }

      const data = await response.json();
      const text =
        data?.candidates?.[0]?.content?.parts
          ?.map((p) => p?.text || '')
          .join('') || '';
      const parsed = extractJsonObject(text);
      if (!parsed) {
        throw new Error('Gemini returned non-JSON output');
      }
      return parsed;
    } catch (err) {
      lastError = err;
      const isRetryable =
        attempt === 1 &&
        (err.name === 'AbortError' || /HTTP 5\d\d/.test(err.message || ''));
      if (!isRetryable) {
        throw err;
      }
    } finally {
      clearTimeout(timer);
    }
  }

  throw lastError || new Error('Gemini request failed');
}

module.exports = {
  isConfigured,
  generateJson,
  fileToInlinePart,
};
