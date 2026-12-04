const express = require('express');
const prisma = require('../utils/prisma');
const { sendSuccess } = require('../utils/response');

const router = express.Router();

router.get('/', async (_req, res) => {
  await prisma.$queryRaw`SELECT 1`;
  return sendSuccess(res, {
    status: 'ok',
    service: 'kaarigar-api',
    database: 'connected',
    timestamp: new Date().toISOString(),
  });
});

module.exports = router;
