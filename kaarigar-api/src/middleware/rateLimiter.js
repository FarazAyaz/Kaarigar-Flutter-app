const rateLimit = require('express-rate-limit');

const isTestMode = process.env.NODE_ENV === 'test';

/**
 * Strict rate limiter for authentication endpoints (login & register)
 * to protect against brute-force and credential stuffing attacks.
 */
const authRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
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

/**
 * General API rate limiter across all routes.
 */
const apiRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  limit: Number.parseInt(process.env.API_RATE_LIMIT_MAX || '300', 10),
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

/**
 * Dedicated rate limiter for the LLM-backed voice parsing endpoint.
 */
const agentRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: Number.parseInt(process.env.AGENT_RATE_LIMIT_MAX || '40', 10),
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => isTestMode,
  handler: (_req, res) => {
    return res.status(429).json({
      success: false,
      message:
        'Too many voice assistant requests right now. Please wait a few minutes and try again.',
    });
  },
});

module.exports = {
  authRateLimiter,
  apiRateLimiter,
  agentRateLimiter,
};
