const test = require('node:test');
const assert = require('node:assert/strict');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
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

async function login(email, password = DEMO_PASS) {
  const { status, json } = await api('/auth/login', {
    method: 'POST',
    body: { email, password },
  });
  assert.equal(status, 200, `Login failed for ${email}: ${JSON.stringify(json)}`);
  return json.data;
}

test('Phase 2: Worker search with availability, distance, and 6 trades', async () => {
  const { status, json } = await api(
    '/workers?availableNow=true&category=ac&fromArea=G-10&sort=distance'
  );
  assert.equal(status, 200, JSON.stringify(json));
  assert.ok(Array.isArray(json.data.workers));
  assert.ok(json.data.workers.length >= 1, 'Expected at least 1 available AC technician');
  const first = json.data.workers[0];
  assert.equal(first.category, 'ac');
  assert.equal(first.isAvailable, true);
  assert.equal(typeof first.distanceKm, 'number');
  assert.equal(typeof first.etaMinutes, 'number');
  assert.equal(typeof first.startingPrice, 'number');
  assert.equal(typeof first.jobsCompleted, 'number');

  // Verify unavailable AC tech (Kashif) is excluded when availableNow=true
  const kashif = json.data.workers.find((w) => w.user.name.includes('Kashif'));
  assert.equal(kashif, undefined, 'Unavailable worker should be hidden when availableNow=true');
});

test('Phase 2: Worker availability toggle guards (unverified blocked, verified allowed)', async () => {
  const unverified = await login('salman.electrician@demo.kaarigar.pk');
  const blocked = await api('/workers/me/availability', {
    method: 'PATCH',
    token: unverified.token,
    body: { isAvailable: true },
  });
  assert.equal(blocked.status, 400, JSON.stringify(blocked.json));

  const verified = await login('imran.electrician@demo.kaarigar.pk');
  const getRes = await api('/workers/me/availability', {
    token: verified.token,
  });
  assert.equal(getRes.status, 200);
  assert.equal(typeof getRes.json.data.isAvailable, 'boolean');

  const offRes = await api('/workers/me/availability', {
    method: 'PATCH',
    token: verified.token,
    body: { isAvailable: false },
  });
  assert.equal(offRes.status, 200);
  assert.equal(offRes.json.data.isAvailable, false);

  const onRes = await api('/workers/me/availability', {
    method: 'PATCH',
    token: verified.token,
    body: { isAvailable: true },
  });
  assert.equal(onRes.status, 200);
  assert.equal(onRes.json.data.isAvailable, true);
});

test('Phase 2: Full booking lifecycle (create -> offer -> accept -> busy guard -> on-the-way -> start code -> complete)', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const otherCustomer = await login('hamza.siddiqui@demo.kaarigar.pk');
  const worker = await login('bilal.ac@demo.kaarigar.pk');

  await api('/workers/me/availability', {
    method: 'PATCH',
    token: worker.token,
    body: { isAvailable: true },
  });

  const searchRes = await api('/workers?category=ac&availableNow=true');
  const bilalProfile = searchRes.json.data.workers.find(
    (w) => w.userId === worker.user.id
  );
  assert.ok(bilalProfile, 'Bilal AC profile should exist and be available');
  const initialCompleted = bilalProfile.jobsCompleted;

  // 1. Create booking with urgency=now (45s requestExpiresAt)
  const createRes = await api('/bookings', {
    method: 'POST',
    token: customer.token,
    body: {
      workerId: bilalProfile.id,
      description: 'Split AC not cooling properly and dripping water indoors.',
      address: 'House 12, Street 5, G-10/2, Islamabad',
      urgency: 'now',
      priceMin: 2500,
      priceMax: 4000,
    },
  });
  assert.equal(createRes.status, 201, JSON.stringify(createRes.json));
  const booking = createRes.json.data.booking;
  assert.equal(booking.status, 'pending');
  assert.equal(booking.urgency, 'now');
  assert.ok(booking.requestExpiresAt, 'requestExpiresAt should be set');

  // Ownership check: other customer cannot read this booking
  const forbiddenRead = await api(`/bookings/${booking.id}`, {
    token: otherCustomer.token,
  });
  assert.equal(forbiddenRead.status, 403);

  // 2. Price offer + accept offer
  const offerRes = await api(`/bookings/${booking.id}/offers`, {
    method: 'POST',
    token: worker.token,
    body: { amount: 3200 },
  });
  assert.equal(offerRes.status, 201, JSON.stringify(offerRes.json));
  const offerId = offerRes.json.data.offer.id;

  const acceptOfferRes = await api(`/offers/${offerId}`, {
    method: 'PATCH',
    token: customer.token,
    body: { action: 'accept' },
  });
  assert.equal(acceptOfferRes.status, 200, JSON.stringify(acceptOfferRes.json));
  assert.equal(acceptOfferRes.json.data.offer.status, 'accepted');

  // 3. Worker accepts booking -> generates startCode + sets worker busy
  const acceptRes = await api(`/bookings/${booking.id}/accept`, {
    method: 'PATCH',
    token: worker.token,
  });
  assert.equal(acceptRes.status, 200, JSON.stringify(acceptRes.json));
  assert.equal(acceptRes.json.data.booking.status, 'accepted');
  assert.equal(acceptRes.json.data.booking.startCode, null, 'Worker must NOT see startCode');

  // Customer fetches booking and sees 4-digit startCode
  const custBookingRes = await api(`/bookings/${booking.id}`, {
    token: customer.token,
  });
  assert.equal(custBookingRes.status, 200);
  const startCode = custBookingRes.json.data.booking.startCode;
  assert.match(startCode, /^\d{4}$/, `Expected 4-digit startCode, got ${startCode}`);
  assert.equal(custBookingRes.json.data.booking.agreedPrice, 3200);

  // 4. Second customer trying to book busy worker gets 409 WORKER_BUSY + alternatives
  const busyRes = await api('/bookings', {
    method: 'POST',
    token: otherCustomer.token,
    body: {
      workerId: bilalProfile.id,
      description: 'Need AC checkup right now',
      address: 'House 8, G-10/4, Islamabad',
      urgency: 'now',
    },
  });
  assert.equal(busyRes.status, 409, JSON.stringify(busyRes.json));
  assert.equal(busyRes.json.code, 'WORKER_BUSY');
  assert.ok(Array.isArray(busyRes.json.data?.alternatives));

  // Worker cannot toggle available while active job is running
  const availDuringJob = await api('/workers/me/availability', {
    method: 'PATCH',
    token: worker.token,
    body: { isAvailable: true },
  });
  assert.equal(availDuringJob.status, 409, JSON.stringify(availDuringJob.json));

  // 5. Worker marks on-the-way with ETA
  const otwRes = await api(`/bookings/${booking.id}/on-the-way`, {
    method: 'PATCH',
    token: worker.token,
    body: { etaMinutes: 14 },
  });
  assert.equal(otwRes.status, 200, JSON.stringify(otwRes.json));
  assert.equal(otwRes.json.data.booking.status, 'on_the_way');
  assert.equal(otwRes.json.data.booking.etaMinutes, 14);

  // 6. Wrong start code fails, correct start code transitions to in_progress
  const wrongCode = startCode === '0000' ? '1111' : '0000';
  const badStart = await api(`/bookings/${booking.id}/start`, {
    method: 'POST',
    token: worker.token,
    body: { code: wrongCode },
  });
  assert.equal(badStart.status, 400);
  assert.equal(badStart.json.code, 'INVALID_START_CODE');

  const goodStart = await api(`/bookings/${booking.id}/start`, {
    method: 'POST',
    token: worker.token,
    body: { code: startCode },
  });
  assert.equal(goodStart.status, 200, JSON.stringify(goodStart.json));
  assert.equal(goodStart.json.data.booking.status, 'in_progress');

  // 7. Complete booking -> increments jobsCompleted
  const completeRes = await api(`/bookings/${booking.id}/complete`, {
    method: 'PATCH',
    token: worker.token,
    body: { cashReceived: 3200 },
  });
  assert.equal(completeRes.status, 200, JSON.stringify(completeRes.json));
  assert.equal(completeRes.json.data.booking.status, 'completed');
  assert.equal(completeRes.json.data.booking.cashReceived, 3200);

  // Worker can now go available again & jobsCompleted increased by 1
  const availAfter = await api('/workers/me/availability', {
    method: 'PATCH',
    token: worker.token,
    body: { isAvailable: true },
  });
  assert.equal(availAfter.status, 200);

  const profileAfter = await api(`/workers/${bilalProfile.id}`);
  const afterWorker = profileAfter.json.data.worker || profileAfter.json.data;
  assert.equal(afterWorker.jobsCompleted, initialCompleted + 1);
});

test('Phase 2: Decline with reason and Cancel freeing worker + 5-attempt start code lockout', async () => {
  const customer = await login('areeba.khan@demo.kaarigar.pk');
  const worker = await login('tariq.plumber@demo.kaarigar.pk');

  await api('/workers/me/availability', {
    method: 'PATCH',
    token: worker.token,
    body: { isAvailable: true },
  });

  const workersRes = await api('/workers?category=plumber&availableNow=true');
  const tariq = workersRes.json.data.workers.find(
    (w) => w.userId === worker.user.id
  );
  assert.ok(tariq);

  // Test Decline with reason code
  const b1 = await api('/bookings', {
    method: 'POST',
    token: customer.token,
    body: {
      workerId: tariq.id,
      description: 'Kitchen sink pipe leaking under counter.',
      address: 'House 4, Street 9, F-8/3',
      urgency: 'today',
    },
  });
  assert.equal(b1.status, 201);

  const decRes = await api(`/bookings/${b1.json.data.booking.id}/decline`, {
    method: 'PATCH',
    token: worker.token,
    body: { declineReasonCode: 'too_far' },
  });
  assert.equal(decRes.status, 200, JSON.stringify(decRes.json));
  assert.equal(decRes.json.data.booking.status, 'declined');
  assert.equal(decRes.json.data.booking.declineReasonCode, 'too_far');

  // Test Accept -> 5 wrong start code attempts -> 429 lockout -> Cancel frees worker
  const b2 = await api('/bookings', {
    method: 'POST',
    token: customer.token,
    body: {
      workerId: tariq.id,
      description: 'Bathroom geyser thermostat replacement needed.',
      address: 'House 4, Street 9, F-8/3',
      urgency: 'now',
    },
  });
  assert.equal(b2.status, 201);
  const b2Id = b2.json.data.booking.id;

  const acc = await api(`/bookings/${b2Id}/accept`, {
    method: 'PATCH',
    token: worker.token,
  });
  assert.equal(acc.status, 200);

  const custView = await api(`/bookings/${b2Id}`, { token: customer.token });
  const wrong = custView.json.data.booking.startCode === '9999' ? '8888' : '9999';

  for (let i = 1; i <= 5; i++) {
    const attempt = await api(`/bookings/${b2Id}/start`, {
      method: 'POST',
      token: worker.token,
      body: { code: wrong },
    });
    assert.equal(attempt.status, 400, `Attempt ${i} should be 400`);
  }
  const sixth = await api(`/bookings/${b2Id}/start`, {
    method: 'POST',
    token: worker.token,
    body: { code: wrong },
  });
  assert.equal(sixth.status, 429, `6th attempt should lock with 429: ${JSON.stringify(sixth.json)}`);
  assert.equal(sixth.json.code, 'START_CODE_LOCKED');

  // Customer cancels -> frees worker back to available
  const cancelRes = await api(`/bookings/${b2Id}/cancel`, {
    method: 'PATCH',
    token: customer.token,
    body: { reason: 'Changed my mind' },
  });
  assert.equal(cancelRes.status, 200, JSON.stringify(cancelRes.json));
  assert.equal(cancelRes.json.data.booking.status, 'cancelled');

  const availNow = await api('/workers/me/availability', { token: worker.token });
  assert.equal(availNow.json.data.isAvailable, true, 'Worker should be freed after customer cancel');
});
