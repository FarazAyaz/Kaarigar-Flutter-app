const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const ADMIN_EMAIL = process.env.SEED_ADMIN_EMAIL || 'admin@kaarigar.pk';
const ADMIN_PASS = process.env.SEED_ADMIN_PASSWORD || 'Kaarigar!Admin#2026';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';

async function api(urlPath, { method = 'GET', token, body } = {}) {
  const headers = { Accept: 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';

  const res = await fetch(`${BASE_URL}${urlPath}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });

  const rawText = await res.text();
  let json = null;
  try {
    json = rawText ? JSON.parse(rawText) : null;
  } catch (_) {
    json = { raw: rawText };
  }
  return { status: res.status, json, rawText };
}

test('Phase 9 Security: Zero passwordHash leaks, 401 invalid token, 403 RBAC, 400 early review, and zero secrets in Flutter app', async () => {
  // 1. Invalid credentials -> 401
  const badLogin = await api('/auth/login', {
    method: 'POST',
    body: { email: 'sara.ahmed@demo.kaarigar.pk', password: 'WrongPassword1' },
  });
  assert.equal(badLogin.status, 401);

  // 2. Duplicate registration -> 409
  const dupReg = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Duplicate Sara',
      email: 'sara.ahmed@demo.kaarigar.pk',
      phone: '0300-5551004',
      password: 'Password123',
      role: 'customer',
    },
  });
  assert.equal(dupReg.status, 409);

  // 3. Invalid / expired token -> 401
  const badToken = await api('/auth/me', { token: 'invalid.jwt.token' });
  assert.equal(badToken.status, 401);

  // 4. Valid customer & admin login — assert zero passwordHash anywhere in responses
  const custLogin = await api('/auth/login', {
    method: 'POST',
    body: { email: 'sara.ahmed@demo.kaarigar.pk', password: DEMO_PASS },
  });
  assert.equal(custLogin.status, 200);
  assert.ok(!custLogin.rawText.includes('passwordHash'), 'Login must never leak passwordHash');

  const adminLogin = await api('/auth/login', {
    method: 'POST',
    body: { email: ADMIN_EMAIL, password: ADMIN_PASS },
  });
  assert.equal(adminLogin.status, 200);
  assert.ok(!adminLogin.rawText.includes('passwordHash'), 'Admin login must never leak passwordHash');

  const custToken = custLogin.json.data.token;
  const adminToken = adminLogin.json.data.token;

  // Check multiple endpoints for passwordHash leakage
  for (const [ep, tok] of [
    ['/auth/me', custToken],
    ['/workers', null],
    ['/admin/workers', adminToken],
    ['/admin/overview', adminToken],
  ]) {
    const r = await api(ep, { token: tok });
    assert.equal(r.status, 200, `Unexpected status on ${ep}`);
    assert.ok(!r.rawText.includes('passwordHash'), `${ep} leaked passwordHash!`);
  }

  // 5. Customer calling admin endpoint -> 403
  const forbidden = await api('/admin/stats', { token: custToken });
  assert.equal(forbidden.status, 403);

  // 6. Early review on a pending booking -> rejected with 400
  const workersRes = await api('/workers?availableNow=true');
  const availWorker = workersRes.json.data.workers[0];
  assert.ok(availWorker, 'Need at least 1 available worker');

  const bRes = await api('/bookings', {
    method: 'POST',
    token: custToken,
    body: {
      workerId: availWorker.id,
      description: 'Testing early review rejection on pending booking.',
      address: 'House 1, G-10, Islamabad',
      urgency: 'today',
    },
  });
  assert.equal(bRes.status, 201);
  const bookingId = bRes.json.data.booking.id;

  const earlyReview = await api('/reviews', {
    method: 'POST',
    token: custToken,
    body: {
      bookingId,
      rating: 5,
      comment: 'Trying to review before completion',
    },
  });
  assert.equal(earlyReview.status, 400);
  assert.match(earlyReview.json.message, /Completed/i);

  // Cleanup booking
  await api(`/bookings/${bookingId}/cancel`, {
    method: 'PATCH',
    token: custToken,
    body: { reason: 'Security test cleanup' },
  });

  // 7. Static scan: verify no GEMINI_API_KEY or AIza* secret exists anywhere in kaarigar-app/lib
  const flutterLibDir = path.resolve(__dirname, '../../kaarigar-app/lib');
  function walk(dir) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) walk(full);
      else if (entry.name.endsWith('.dart')) {
        const content = fs.readFileSync(full, 'utf8');
        assert.ok(!content.includes('GEMINI_API_KEY'), `Found GEMINI_API_KEY in ${full}`);
        assert.ok(!/AIza[0-9A-Za-z_-]{20,}/.test(content), `Found Google API key in ${full}`);
      }
    }
  }
  walk(flutterLibDir);
});
