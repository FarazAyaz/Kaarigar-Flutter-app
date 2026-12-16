const test = require('node:test');
const assert = require('node:assert/strict');
const prisma = require('../src/utils/prisma');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';

test('GET /health returns 200 with backend status, API availability, DB connectivity, and safe env info', async () => {
  const res = await fetch(`${BASE_URL}/health`, {
    headers: { Accept: 'application/json' },
  });
  const json = await res.json();

  assert.equal(res.status, 200);
  assert.equal(json.success, true);
  assert.equal(json.data.status, 'ok');
  assert.equal(json.data.service, 'kaarigar-api');
  assert.equal(json.data.api, 'available');
  assert.equal(json.data.database, 'connected');
  assert.equal(json.data.databaseQuery, 'SELECT 1 OK');
  assert.equal(typeof json.data.uptimeSeconds, 'number');
  assert.ok(typeof json.data.environment === 'string' && json.data.environment.length > 0);

  // Ensure no secrets are ever exposed in /health
  const serialized = JSON.stringify(json);
  assert.equal(serialized.includes('DATABASE_URL'), false);
  assert.equal(serialized.includes('JWT_SECRET'), false);
  assert.equal(serialized.includes('postgres://'), false);
});

test('GET /health returns 503 DB_UNAVAILABLE when PostgreSQL query fails', async () => {
  const originalQueryRaw = prisma.$queryRaw;
  prisma.$queryRaw = async () => {
    throw new Error('Simulated PostgreSQL outage');
  };

  try {
    // Load router directly against an in-process Express app only if running unit check,
    // or verify health route logic cleanly without altering live server process.
    const express = require('express');
    const healthRouter = require('../src/routes/health.routes');
    const app = express();
    app.use('/health', healthRouter);

    const server = app.listen(0);
    const port = server.address().port;
    try {
      const res = await fetch(`http://localhost:${port}/health`);
      const json = await res.json();
      assert.equal(res.status, 503);
      assert.equal(json.success, false);
      assert.equal(json.code, 'DB_UNAVAILABLE');
      assert.equal(json.data.api, 'available');
      assert.equal(json.data.database, 'disconnected');
    } finally {
      server.close();
    }
  } finally {
    prisma.$queryRaw = originalQueryRaw;
  }
});
