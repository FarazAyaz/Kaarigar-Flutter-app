const test = require('node:test');
const assert = require('node:assert/strict');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';

async function api(path, { method = 'GET', body } = {}) {
  const headers = { Accept: 'application/json' };
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const res = await fetch(`${BASE_URL}${path}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json = {};
  try {
    json = text ? JSON.parse(text) : {};
  } catch (_) {}
  return { status: res.status, json, text };
}

test('Phase 3 Guest Security Audit: All protected endpoints reject unauthenticated requests with 401 and public /workers leaks no private fields', async () => {
  // 1. All protected endpoints must reject guests with 401
  const protectedChecks = [
    ['GET', '/auth/me'],
    ['GET', '/bookings/me'],
    ['GET', '/bookings/incoming'],
    ['POST', '/bookings'],
    ['GET', '/messages/threads'],
    ['GET', '/bookings/nonexistent-id/messages'],
    ['GET', '/complaints/me'],
    ['GET', '/workers/me/profile'],
    ['GET', '/verification/me'],
    ['GET', '/admin/stats'],
  ];

  for (const [method, path] of protectedChecks) {
    const res = await api(path, {
      method,
      body: method === 'POST' ? {} : undefined,
    });
    assert.equal(
      res.status,
      401,
      `Expected 401 for unauthenticated ${method} ${path}, got ${res.status}`
    );
  }

  // 2. Public worker listing succeeds without token and exposes zero private fields
  const workersRes = await api('/workers?verified=true&limit=10');
  assert.equal(workersRes.status, 200);
  assert.ok(Array.isArray(workersRes.json.data?.workers));
  assert.ok(workersRes.json.data.workers.length > 0);
  assert.equal(workersRes.text.includes('passwordHash'), false);
  assert.equal(workersRes.text.includes('cnicNumber'), false);
  for (const w of workersRes.json.data.workers) {
    assert.equal(w.user?.email, undefined);
    assert.equal(w.user?.passwordHash, undefined);
  }

  // 3. Public POST /agent/guest (Kaarigar Buddy) works without JWT, stays grounded, and gates protected actions
  const faqQuestions = [
    'How does Kaarigar work?',
    'What services does Kaarigar offer?',
    'How can I book a worker?',
    'How can I find a verified worker?',
    'How does worker verification work?',
    'How can I contact a worker?',
  ];
  for (const q of faqQuestions) {
    const r = await api('/agent/guest', {
      method: 'POST',
      body: { message: q, locale: 'en' },
    });
    assert.equal(r.status, 200, `FAQ failed for "${q}"`);
    assert.equal(r.json.data?.requiresAuth, false);
    assert.equal(r.json.data?.source, 'rule_based');
    assert.ok((r.json.data?.replyText || '').length > 20);
  }

  // Service lookup returns real verified public workers and zero private fields
  const elecRes = await api('/agent/guest', {
    method: 'POST',
    body: { message: 'I need an electrician.', locale: 'en' },
  });
  assert.equal(elecRes.status, 200);
  assert.equal(elecRes.json.data?.suggestedCategory, 'electrician');
  assert.equal(elecRes.json.data?.requiresAuth, false);
  assert.ok(elecRes.json.data.workers.length > 0);
  assert.equal(elecRes.text.includes('passwordHash'), false);
  assert.equal(elecRes.text.includes('cnicNumber'), false);

  // Protected requests inside Kaarigar Buddy strictly require authentication
  for (const guardedPrompt of [
    'Show my booking status',
    'Open my chat messages',
    'Book an electrician for me right now',
    'Show my account details',
  ]) {
    const r = await api('/agent/guest', {
      method: 'POST',
      body: { message: guardedPrompt, locale: 'en' },
    });
    assert.equal(r.status, 200);
    assert.equal(
      r.json.data?.requiresAuth,
      true,
      `Expected requiresAuth=true for "${guardedPrompt}"`
    );
    assert.equal(r.json.data.workers.length, 0);
  }

  // Urdu prompt & unsupported question fallback
  const urduRes = await api('/agent/guest', {
    method: 'POST',
    body: { message: 'مجھے پلمبر چاہیے', locale: 'ur' },
  });
  assert.equal(urduRes.status, 200);
  assert.equal(urduRes.json.data?.suggestedCategory, 'plumber');

  const offTopic = await api('/agent/guest', {
    method: 'POST',
    body: { message: 'What is the weather on Mars?', locale: 'en' },
  });
  assert.equal(offTopic.status, 200);
  assert.equal(offTopic.json.data?.requiresAuth, false);
  assert.equal(offTopic.json.data?.source, 'rule_based');
});
