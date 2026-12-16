const { Prisma } = require('@prisma/client');
const { ZodError } = require('zod');
const multer = require('multer');
const AppError = require('../utils/AppError');
const env = require('../utils/env');
const { getRequestLocale, localizeErrorMessage } = require('../utils/i18n');

function notFoundHandler(req, res) {
  const isUr = getRequestLocale(req) === 'ur';
  return res.status(404).json({
    success: false,
    message: isUr
      ? `مطلوبہ راستہ موجود نہیں: ${req.method} ${req.originalUrl}`
      : `Route not found: ${req.method} ${req.originalUrl}`,
  });
}

function errorHandler(err, req, res, _next) {
  const locale = getRequestLocale(req);

  if (err instanceof AppError) {
    const payload = {
      success: false,
      message: localizeErrorMessage(err.message, locale),
    };
    if (err.code) {
      payload.code = err.code;
    }
    if (err.data !== undefined) {
      payload.data = err.data;
    }
    if (err.errors && err.errors.length > 0) {
      payload.errors = err.errors;
    }
    return res.status(err.statusCode).json(payload);
  }

  if (err instanceof ZodError) {
    return res.status(400).json({
      success: false,
      message: localizeErrorMessage('Validation failed', locale),
      errors: err.issues.map((issue) => ({
        field: issue.path.join('.') || 'body',
        message: issue.message,
      })),
    });
  }

  if (err instanceof multer.MulterError) {
    return res.status(400).json({
      success: false,
      message: err.message || 'File upload error',
    });
  }

  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return res.status(400).json({
      success: false,
      message: 'Invalid JSON payload in request body.',
    });
  }

  if (err.name === 'TokenExpiredError') {
    return res.status(401).json({
      success: false,
      message: localizeErrorMessage('Token expired. Please log in again.', locale),
    });
  }

  if (err.name === 'JsonWebTokenError') {
    return res.status(401).json({
      success: false,
      message: localizeErrorMessage('Invalid authentication token.', locale),
    });
  }

  if (err instanceof Prisma.PrismaClientKnownRequestError) {
    if (err.code === 'P2002') {
      const target = Array.isArray(err.meta?.target) ? err.meta.target.join(', ') : 'field';
      return res.status(409).json({
        success: false,
        message: `A record with this ${target} already exists.`,
      });
    }
    if (err.code === 'P2025') {
      return res.status(404).json({
        success: false,
        message: 'Requested record was not found.',
      });
    }
    if (err.code === 'P2003') {
      return res.status(400).json({
        success: false,
        message: 'Invalid reference to a related record.',
      });
    }
  }

  if (env.nodeEnv === 'production') {
    // Log minimal diagnostic context for Railway logs without exposing secrets or stack traces to clients
    console.error('[500 Unhandled Error]', {
      method: req.method,
      path: req.originalUrl,
      name: err?.name || 'Error',
      message: err?.message || 'Unexpected error',
    });
  } else {
    console.error('Unhandled error:', err);
  }

  return res.status(500).json({
    success: false,
    message: 'Internal server error. Please try again later.',
  });
}

module.exports = {
  notFoundHandler,
  errorHandler,
};
