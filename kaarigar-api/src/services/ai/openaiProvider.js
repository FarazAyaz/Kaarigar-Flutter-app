const fs = require('node:fs');
const path = require('node:path');
const env = require('../../utils/env');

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

function isConfigured() {
  return env.isRealSecret(env.openaiApiKey);
}

async function generateJson({ systemPrompt, messages = [], temperature = 0.2 }) {
  if (!isConfigured()) {
    throw new Error('OPENAI_API_KEY is not configured');
  }

  const baseUrl = env.openaiBaseUrl.replace(/\/+$/, '');
  const url = `${baseUrl}/chat/completions`;
  const timeoutMs = env.llmTimeoutMs || 12000;

  const formattedMessages = [];
  if (systemPrompt) {
    formattedMessages.push({ role: 'system', content: systemPrompt });
  }
  for (const m of messages) {
    if (!m || !m.content) continue;
    formattedMessages.push({
      role: m.role === 'assistant' ? 'assistant' : 'user',
      content: String(m.content),
    });
  }

  const payloadBody = JSON.stringify({
    model: env.openaiModel || 'gpt-4o-mini',
    temperature,
    response_format: { type: 'json_object' },
    messages: formattedMessages,
  });

  let lastError = null;
  for (let attempt = 1; attempt <= 2; attempt += 1) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);

    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${env.openaiApiKey}`,
        },
        signal: controller.signal,
        body: payloadBody,
      });

      if (response.status === 429) {
        throw new Error('OpenAI API quota exhausted (HTTP 429)');
      }

      if (response.status >= 500 && attempt === 1) {
        lastError = new Error(`OpenAI API HTTP ${response.status}`);
        continue;
      }

      if (!response.ok) {
        throw new Error(`OpenAI API HTTP ${response.status}`);
      }

      const data = await response.json();
      const rawText = data?.choices?.[0]?.message?.content || '';
      const parsed = extractJsonObject(rawText);
      if (!parsed) {
        throw new Error('OpenAI returned non-JSON output');
      }
      return parsed;
    } catch (err) {
      lastError = err;
      const isRetryable =
        attempt === 1 &&
        (err.name === 'AbortError' || /HTTP 5\d\d/.test(err.message || ''));
      if (!isRetryable) throw err;
    } finally {
      clearTimeout(timer);
    }
  }

  throw lastError || new Error('OpenAI request failed');
}

/**
 * Real server-side audio transcription via OpenAI-compatible Whisper endpoint
 * (supports Urdu, Roman Urdu, Punjabi & mixed Urdu-English speech).
 */
async function transcribeAudioFile({ filePath, mimeType, languageHint = '' }) {
  if (!isConfigured()) {
    throw new Error('OPENAI_API_KEY is not configured');
  }
  if (!filePath || !fs.existsSync(filePath)) {
    throw new Error('Audio file does not exist on disk');
  }

  const baseUrl = env.openaiBaseUrl.replace(/\/+$/, '');
  const url = `${baseUrl}/audio/transcriptions`;
  const timeoutMs = Math.max(env.llmTimeoutMs || 12000, 20000);

  const bytes = fs.readFileSync(filePath);
  const fileName = path.basename(filePath) || 'voice.m4a';
  const form = new FormData();
  form.append(
    'file',
    new Blob([bytes], { type: mimeType || 'audio/mp4' }),
    fileName
  );
  form.append('model', env.openaiWhisperModel || 'whisper-1');
  if (languageHint && ['ur', 'en'].includes(languageHint.slice(0, 2).toLowerCase())) {
    form.append('language', languageHint.slice(0, 2).toLowerCase());
  }
  form.append(
    'prompt',
    'Kaarigar home services Pakistan: electrician, plumber, AC technician, carpenter, mechanic, painter, Islamabad, Rawalpindi, G-10, G-11, F-8, I-8, Saddar, Bahria Town, DHA, Urdu and English.'
  );

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.openaiApiKey}`,
      },
      signal: controller.signal,
      body: form,
    });

    if (!response.ok) {
      throw new Error(`Whisper transcription HTTP ${response.status}`);
    }

    const data = await response.json();
    const transcript = typeof data?.text === 'string' ? data.text.trim() : '';
    if (!transcript) {
      throw new Error('Whisper returned empty transcript');
    }

    return {
      transcript,
      language: /[\u0600-\u06FF]/.test(transcript) ? 'ur' : (languageHint.startsWith('ur') ? 'ur' : 'en'),
      transcribed: true,
      source: 'openai',
    };
  } finally {
    clearTimeout(timer);
  }
}

module.exports = {
  isConfigured,
  generateJson,
  transcribeAudioFile,
};
