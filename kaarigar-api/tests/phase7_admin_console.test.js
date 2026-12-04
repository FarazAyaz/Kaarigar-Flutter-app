const test = require('node:test');
const assert = require('node:assert/strict');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const ADMIN_EMAIL = process.env.SEED_ADMIN_EMAIL || 'admin@kaarigar.pk';
const ADMIN_PASS = process.env.SEED_ADMIN_PASSWORD || 'Kaarigar!Admin#2026';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';

async function api(path, { method = 'GET', token, body } = {}) {
  const headers = { Accept: 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';

  const res = await fetch(`${BASE_URL}${path}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });

  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch (_) {
    json = { raw: text };
  }
  return { status: res.status, json };
}

async function login(email, password) {
  const { status, json } = await api('/auth/login', {
    method: 'POST',
    body: { email, password },
  });
  assert.equal(status, 200, `Login failed for ${email}: ${JSON.stringify(json)}`);
  return json.data;
}

test('Phase 7: Admin endpoints enforce 403 for customers and return overview, workers, bookings, flags, and trust', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk', DEMO_PASS);
  const admin = await login(ADMIN_EMAIL, ADMIN_PASS);

  // Non-admin blocked with 403
  for (const path of ['/admin/overview', '/admin/workers', '/admin/bookings', '/admin/flags', '/admin/trust']) {
    const blocked = await api(path, { token: customer.token });
    assert.equal(blocked.status, 403, `Expected 403 on ${path} for customer`);
  }

  // Admin overview (A1)
  const ov = await api('/admin/overview', { token: admin.token });
  assert.equal(ov.status, 200, JSON.stringify(ov.json));
  assert.equal(ov.json.data.doubleBookingCount, 0);
  assert.equal(ov.json.data.weeklyByTrade.length, 7);

  // Admin workers & suspend / unsuspend (A2)
  const workers = await api('/admin/workers?tab=all', { token: admin.token });
  assert.equal(workers.status, 200);
  assert.ok(workers.json.data.workers.length >= 6);
  const sample = workers.json.data.workers[0];

  const susp = await api(`/admin/workers/${sample.id}/suspend`, {
    method: 'PATCH',
    token: admin.token,
  });
  assert.equal(susp.status, 200);
  assert.equal(susp.json.data.worker.isSuspended, true);

  const unsusp = await api(`/admin/workers/${sample.id}/unsuspend`, {
    method: 'PATCH',
    token: admin.token,
  });
  assert.equal(unsusp.status, 200);
  assert.equal(unsusp.json.data.worker.isSuspended, false);

  // Admin bookings (A3)
  const bookings = await api('/admin/bookings', { token: admin.token });
  assert.equal(bookings.status, 200);
  assert.ok(Array.isArray(bookings.json.data.bookings));

  // Admin flags & trust (A4)
  const flags = await api('/admin/flags', { token: admin.token });
  assert.equal(flags.status, 200);
  assert.ok(Array.isArray(flags.json.data.flags));

  const trust = await api('/admin/trust', { token: admin.token });
  assert.equal(trust.status, 200);
  assert.ok(trust.json.data.distribution);
});
