const fs = require('node:fs');
const env = require('../../utils/env');

const GEMINI_TIMEOUT_MS = Math.max(env.llmTimeoutMs || 0, 28000);
const MAX_IMAGE_BYTES =
  (Number.parseInt(process.env.UPLOAD_MAX_MB || '5', 10) || 5) * 1024 * 1024;

function getApiKey() {
  return env.geminiApiKey;
}

function getModel() {
  return env.geminiModel;
}

function makeGeminiError(message, code, status = null) {
  const err = new Error(message);
  err.code = code;
  if (status) err.status = status;
  return err;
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

/**
 * Checks real file header (magic bytes) so renamed text/corrupt files are
 * rejected before sending anything to Gemini Vision.
 */
function detectImageMimeFromBytes(buffer) {
  if (!Buffer.isBuffer(buffer) || buffer.length < 12) return null;
  // JPEG: FF D8 FF
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return 'image/jpeg';
  }
  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47
  ) {
    return 'image/png';
  }
  // WebP: RIFF....WEBP
  if (
    buffer.subarray(0, 4).toString('ascii') === 'RIFF' &&
    buffer.subarray(8, 12).toString('ascii') === 'WEBP'
  ) {
    return 'image/webp';
  }
  return null;
}

function validateImageFile(filePath) {
  if (!filePath || !fs.existsSync(filePath)) {
    return { valid: false, reason: 'Image file could not be found.' };
  }
  const stat = fs.statSync(filePath);
  if (stat.size <= 0) {
    return { valid: false, reason: 'Uploaded image file is empty.' };
  }
  if (stat.size > MAX_IMAGE_BYTES) {
    return { valid: false, reason: 'Image file exceeds the maximum allowed size.' };
  }

  const fd = fs.openSync(filePath, 'r');
  try {
    const header = Buffer.alloc(12);
    const bytesRead = fs.readSync(fd, header, 0, 12, 0);
    const detectedMime = detectImageMimeFromBytes(header.subarray(0, bytesRead));
    if (!detectedMime) {
      return {
        valid: false,
        reason: 'Invalid or corrupted image file. Please upload a valid JPG, PNG, or WebP photo.',
      };
    }
    return { valid: true, mimeType: detectedMime };
  } finally {
    fs.closeSync(fd);
  }
}

function fileToInlinePart(filePath, mimeType) {
  const bytes = fs.readFileSync(filePath);
  const detectedMime = detectImageMimeFromBytes(bytes);
  return {
    inlineData: {
      mimeType: detectedMime || mimeType || 'application/octet-stream',
      data: bytes.toString('base64'),
    },
  };
}

function isConfigured() {
  return env.isRealSecret(getApiKey());
}

/**
 * Calls Google Gemini REST API for strict JSON output.
 * API key is sent in the `x-goog-api-key` header (never placed in URLs or logs).
 */
async function generateJson({
  systemPrompt,
  userParts,
  contents,
  temperature = 0.2,
}) {
  const apiKey = getApiKey();
  if (!env.isRealSecret(apiKey)) {
    throw makeGeminiError('GEMINI_API_KEY is not configured', 'GEMINI_KEY_MISSING');
  }

  const model = getModel();
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    model
  )}:generateContent`;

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
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        signal: controller.signal,
        body: payloadBody,
      });

      if (response.status === 429) {
        console.warn(`[gemini] HTTP 429 rate limit for model=${model}`);
        throw makeGeminiError(
          'Gemini API rate limit or quota exceeded (HTTP 429)',
          'GEMINI_RATE_LIMIT',
          429
        );
      }

      if (response.status === 400) {
        const errBody = await response.json().catch(() => null);
        const reason = errBody?.error?.status || 'BAD_REQUEST';
        console.warn(`[gemini] HTTP 400 (${reason}) for model=${model}`);
        throw makeGeminiError(
          `Gemini API HTTP 400 (${reason})`,
          'GEMINI_BAD_REQUEST',
          400
        );
      }

      if (response.status === 401 || response.status === 403) {
        const errBody = await response.json().catch(() => null);
        const reason = errBody?.error?.status || 'AUTH_ERROR';
        console.warn(`[gemini] HTTP ${response.status} (${reason}) for model=${model}`);
        throw makeGeminiError(
          `Gemini API authentication failed (HTTP ${response.status})`,
          'GEMINI_AUTH_ERROR',
          response.status
        );
      }

      if (response.status === 404) {
        console.warn(`[gemini] HTTP 404 model not found: model=${model}`);
        throw makeGeminiError(
          `Gemini model not found (HTTP 404): ${model}`,
          'GEMINI_MODEL_NOT_FOUND',
          404
        );
      }

      if (response.status >= 500 && attempt === 1) {
        lastError = makeGeminiError(
          `Gemini API HTTP ${response.status}`,
          'GEMINI_API_ERROR',
          response.status
        );
        continue;
      }

      if (!response.ok) {
        throw makeGeminiError(
          `Gemini API HTTP ${response.status}`,
          'GEMINI_API_ERROR',
          response.status
        );
      }

      const data = await response.json();
      const text =
        data?.candidates?.[0]?.content?.parts
          ?.map((p) => p?.text || '')
          .join('') || '';
      const parsed = extractJsonObject(text);
      if (!parsed) {
        throw makeGeminiError(
          'Gemini returned non-JSON output',
          'GEMINI_INVALID_JSON'
        );
      }
      return parsed;
    } catch (err) {
      if (err?.name === 'AbortError') {
        console.warn(`[gemini] Request timed out after ${GEMINI_TIMEOUT_MS}ms for model=${model}`);
        throw makeGeminiError(
          `Gemini API request timed out after ${GEMINI_TIMEOUT_MS}ms`,
          'GEMINI_TIMEOUT',
          504
        );
      }
      lastError = err;
      const isRetryable = attempt === 1 && /HTTP 5\d\d/.test(err.message || '');
      if (!isRetryable) {
        if (!err.code || typeof err.code !== 'string') {
          err.code = 'GEMINI_API_ERROR';
        }
        throw err;
      }
    } finally {
      clearTimeout(timer);
    }
  }

  throw lastError || makeGeminiError('Gemini request failed', 'GEMINI_API_ERROR');
}

module.exports = {
  isConfigured,
  generateJson,
  fileToInlinePart,
  validateImageFile,
  detectImageMimeFromBytes,
};
