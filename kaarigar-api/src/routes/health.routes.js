const express = require('express');
const prisma = require('../utils/prisma');
const env = require('../utils/env');
const geminiProvider = require('../services/ai/geminiProvider');
const { sendSuccess } = require('../utils/response');

const router = express.Router();

router.get('/', async (_req, res) => {
  const timestamp = new Date().toISOString();
  const uptimeSeconds = Math.round(process.uptime());

  try {
    const rows = await prisma.$queryRaw`SELECT 1 AS ok`;
    const queryOk = Array.isArray(rows) && rows.length > 0;
    if (!queryOk) {
      throw new Error('SELECT 1 returned no rows');
    }

    return sendSuccess(res, {
      status: 'ok',
      service: 'kaarigar-api',
      api: 'available',
      database: 'connected',
      databaseQuery: 'SELECT 1 OK',
      environment: env.nodeEnv,
      geminiConfigured: geminiProvider.isConfigured(),
      geminiModel: env.geminiModel,
      uptimeSeconds,
      timestamp,
    });
  } catch (_) {
    return res.status(503).json({
      success: false,
      code: 'DB_UNAVAILABLE',
      message: 'Backend is running, but the PostgreSQL database is unavailable.',
      data: {
        status: 'unhealthy',
        service: 'kaarigar-api',
        api: 'available',
        database: 'disconnected',
        databaseQuery: 'FAILED',
        environment: env.nodeEnv,
        uptimeSeconds,
        timestamp,
      },
    });
  }
});

module.exports = router;
