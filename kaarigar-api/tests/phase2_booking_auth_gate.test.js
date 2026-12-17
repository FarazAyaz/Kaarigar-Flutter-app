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
  const json = await res.json().catch(() => ({}));
  return { status: res.status, json };
}

test('Phase 2 Booking Authorization: Guest gets 401, Worker & Admin get 403, Customer succeeds', async () => {
  // 1. Public discovery works without a token
  const pub = await api('/workers?verified=true&availableNow=true&limit=5');
  assert.equal(pub.status, 200);
  assert.ok(Array.isArray(pub.json.data?.workers));
  assert.ok(pub.json.data.workers.length > 0);
  const workerId = pub.json.data.workers[0].id;

  const validBookingBody = {
    workerId,
    description: 'Check main breaker tripping issue',
    address: 'House 10, Street 5, G-10 Islamabad',
    scheduledDate: new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString(),
  };

  // 2. Guest (no token) calling POST /bookings -> 401 Unauthorized
  const guestRes = await api('/bookings', {
    method: 'POST',
    body: validBookingBody,
  });
  assert.equal(guestRes.status, 401);

  // 3. Worker calling POST /bookings -> 403 Forbidden
  const workerEmail = `phase2.worker.${Date.now()}@test.kaarigar.pk`;
  const workerReg = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Phase2 Test Worker',
      email: workerEmail,
      phone: '0300-5559901',
      password: 'Password123',
      role: 'worker',
    },
  });
  assert.equal(workerReg.status, 201);
  const workerRes = await api('/bookings', {
    method: 'POST',
    token: workerReg.json.data.token,
    body: validBookingBody,
  });
  assert.equal(workerRes.status, 403);

  // 4. Admin calling POST /bookings -> 403 Forbidden
  const adminLogin = await api('/auth/login', {
    method: 'POST',
    body: {
      email: ADMIN_EMAIL,
      password: ADMIN_PASS,
    },
  });
  assert.equal(adminLogin.status, 200);
  const adminRes = await api('/bookings', {
    method: 'POST',
    token: adminLogin.json.data.token,
    body: validBookingBody,
  });
  assert.equal(adminRes.status, 403);

  // 5. Authenticated customer calling POST /bookings -> 201 Created, then clean up via cancel
  const custLogin = await api('/auth/login', {
    method: 'POST',
    body: {
      email: 'sara.ahmed@demo.kaarigar.pk',
      password: DEMO_PASS,
    },
  });
  assert.equal(custLogin.status, 200);
  const custToken = custLogin.json.data.token;
  const custRes = await api('/bookings', {
    method: 'POST',
    token: custToken,
    body: validBookingBody,
  });
  assert.equal(custRes.status, 201);
  const bookingId = custRes.json.data?.booking?.id;
  assert.ok(bookingId);

  // Cancel test booking so seeded DB state stays clean
  const cancelRes = await api(`/bookings/${bookingId}/cancel`, {
    method: 'PATCH',
    token: custToken,
    body: { reason: 'Automated Phase 2 authorization test cleanup' },
  });
  assert.equal(cancelRes.status, 200);
});
