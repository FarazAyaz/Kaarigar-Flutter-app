const rateLimit = require('express-rate-limit');

const isTestMode = process.env.NODE_ENV === 'test';

const authRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: Number.parseInt(process.env.AUTH_RATE_LIMIT_MAX || '25', 10),
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => isTestMode,
  handler: (_req, res) => {
    return res.status(429).json({
      success: false,
      message:
        'Too many authentication attempts from this device. Please wait 15 minutes and try again.',
    });
  },
});

const apiRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: Number.parseInt(process.env.API_RATE_LIMIT_MAX || '900', 10),
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => isTestMode,
  handler: (_req, res) => {
    return res.status(429).json({
      success: false,
      message: 'Too many requests. Please slow down and try again shortly.',
    });
  },
});

const chatRateLimiter = rateLimit({
  windowMs: 5 * 60 * 1000,
  limit: Number.parseInt(process.env.CHAT_RATE_LIMIT_MAX || '80', 10),
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => isTestMode,
  handler: (_req, res) => {
    return res.status(429).json({
      success: false,
      message: 'Too many chat messages sent in a short time. Please pause briefly.',
    });
  },
});

const agentRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: Number.parseInt(process.env.AGENT_RATE_LIMIT_MAX || '60', 10),
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => isTestMode,
  handler: (_req, res) => {
    return res.status(429).json({
      success: false,
      message:
        'Too many AI assistant requests right now. Please wait a few minutes and try again.',
    });
  },
});

module.exports = {
  authRateLimiter,
  apiRateLimiter,
  chatRateLimiter,
  agentRateLimiter,
};
