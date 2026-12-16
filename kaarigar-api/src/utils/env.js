require('dotenv').config({ quiet: true });

function requireEnv(key) {
  const value = process.env[key];
  if (!value || !value.trim()) {
    throw new Error(`Missing required environment variable: ${key}`);
  }
  return value.trim();
}

function isRealSecret(value) {
  if (!value || typeof value !== 'string') return false;
  const trimmed = value.trim();
  if (trimmed.length < 12) return false;
  const lower = trimmed.toLowerCase();
  if (
    lower.startsWith('your_') ||
    lower.startsWith('replace-') ||
    lower.startsWith('replace_') ||
    lower.includes('placeholder') ||
    lower.includes('example') ||
    lower.includes('changeme')
  ) {
    return false;
  }
  return true;
}

const env = {
  host: (process.env.HOST || '0.0.0.0').trim(),
  port: Number.parseInt(process.env.PORT || '5000', 10),
  nodeEnv: process.env.NODE_ENV || 'development',
  corsOrigin: process.env.CORS_ORIGIN || '*',
  databaseUrl: requireEnv('DATABASE_URL'),
  jwtSecret: requireEnv('JWT_SECRET'),
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  // Server-side LLM & transcription keys (NEVER exposed to clients)
  geminiApiKey: (process.env.GEMINI_API_KEY || '').trim(),
  geminiModel: (process.env.GEMINI_MODEL || 'gemini-2.0-flash').trim(),
  openaiApiKey: (process.env.OPENAI_API_KEY || '').trim(),
  openaiBaseUrl: (
    process.env.OPENAI_BASE_URL || 'https://api.openai.com/v1'
  ).trim(),
  openaiModel: (process.env.OPENAI_MODEL || 'gpt-4o-mini').trim(),
  openaiWhisperModel: (process.env.OPENAI_WHISPER_MODEL || 'whisper-1').trim(),
  llmTimeoutMs: Number.parseInt(process.env.LLM_TIMEOUT_MS || '12000', 10),
  isRealSecret,
};

if (env.jwtSecret.length < 16) {
  throw new Error('JWT_SECRET must be at least 16 characters long.');
}

module.exports = env;
