const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const dotenv = require('dotenv');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const envFile = fs.existsSync('.env') ? dotenv.parse(fs.readFileSync('.env')) : {};
const DEMO_PASS =
  process.env.SEED_DEMO_PASSWORD || envFile.DEMO_USER_PASSWORD || 'DemoUser#2026';

async function api(urlPath, { method = 'GET', token, body } = {}) {
  const headers = { Accept: 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';

  const res = await fetch(`${BASE_URL}${urlPath}`, {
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

async function login(email) {
  const { status, json } = await api('/auth/login', {
    method: 'POST',
    body: { email, password: DEMO_PASS },
  });
  assert.equal(status, 200, `Login failed for ${email}: ${JSON.stringify(json)}`);
  return json.data;
}

test('Voice Agent Phase 2: Multi-turn Urdu home mechanic -> AC -> Cooling -> G-10 -> Real DB workers & confirmation-gated booking', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const sessionId = `test_multi_${Date.now()}`;

  // Turn 1: Ambiguous "Mujhe ghar ke liye mechanic chahiye."
  const t1 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Mujhe ghar ke liye mechanic chahiye.',
      locale: 'ur-PK',
      sessionId,
      resetSession: true,
    },
  });
  assert.equal(t1.status, 200);
  assert.equal(t1.json.data.needsFollowUp, true);
  assert.equal(t1.json.data.category, null);
  assert.match(t1.json.data.replyText, /اے سی/);

  // Turn 2: "AC ka." -> remembers session, asks symptom (NOT trade again!)
  const t2 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: { transcript: 'AC ka.', locale: 'ur-PK', sessionId },
  });
  assert.equal(t2.status, 200);
  assert.equal(t2.json.data.category, 'ac');
  assert.equal(t2.json.data.needsFollowUp, true);
  assert.match(t2.json.data.replyText, /ٹھنڈا/);

  // Turn 3: "Cooling nahi kar raha." -> remembers AC + symptom, asks area
  const t3 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: { transcript: 'Cooling nahi kar raha.', locale: 'ur-PK', sessionId },
  });
  assert.equal(t3.status, 200);
  assert.equal(t3.json.data.category, 'ac');
  assert.equal(t3.json.data.area, null);
  assert.equal(t3.json.data.needsFollowUp, true);
  assert.match(t3.json.data.replyText, /علاقے/);

  // Turn 4: "G-10" -> remembers AC + cooling + G-10, fetches REAL DB AC workers & prepares confirmation!
  const t4 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: { transcript: 'G-10', locale: 'ur-PK', sessionId },
  });
  assert.equal(t4.status, 200);
  assert.equal(t4.json.data.category, 'ac');
  assert.equal(t4.json.data.area, 'G-10');
  assert.ok(Array.isArray(t4.json.data.workers) && t4.json.data.workers.length > 0, 'Must return real verified DB workers');
  assert.equal(t4.json.data.pendingAction?.type, 'create_booking', 'Must require confirmation before creating booking');

  // Turn 5: Explicit confirm via POST /agent/confirm -> creates REAL booking in PostgreSQL!
  const confirmCreate = await api('/agent/confirm', {
    method: 'POST',
    token: customer.token,
    body: {
      sessionId,
      actionType: 'create_booking',
      confirm: true,
      locale: 'ur-PK',
    },
  });
  assert.equal(confirmCreate.status, 200, JSON.stringify(confirmCreate.json));
  assert.equal(confirmCreate.json.data.executed, true);
  const createdBookingId = confirmCreate.json.data.booking?.id;
  assert.ok(createdBookingId, 'Booking must be created after explicit confirmation');

  // Scenario 4: "Meri booking kahan tak pohanchi?" -> returns REAL booking status!
  const statusRes = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Meri booking kahan tak pohanchi?',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(statusRes.status, 200);
  assert.equal(statusRes.json.data.intent, 'booking_status');
  assert.equal(statusRes.json.data.uiAction?.type, 'open_bookings');
  assert.ok(statusRes.json.data.bookings.some((b) => b.id === createdBookingId));

  // Scenario 7: "Mujhe apni booking cancel karni hai." -> asks confirmation first, does NOT cancel immediately!
  const cancelPrep = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Mujhe apni booking cancel karni hai.',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(cancelPrep.status, 200);
  assert.equal(cancelPrep.json.data.intent, 'cancel_booking');
  assert.equal(cancelPrep.json.data.pendingAction?.type, 'cancel_booking');

  // Verify booking is STILL pending before confirmation!
  const beforeConfirm = await api(`/bookings/${createdBookingId}`, { token: customer.token });
  assert.equal(beforeConfirm.json.data.booking.status, 'pending');

  // Confirm cancellation via POST /agent/confirm -> cancels REAL booking cleanly!
  const confirmCancel = await api('/agent/confirm', {
    method: 'POST',
    token: customer.token,
    body: {
      sessionId,
      actionType: 'cancel_booking',
      confirm: true,
      locale: 'ur-PK',
    },
  });
  assert.equal(confirmCancel.status, 200, JSON.stringify(confirmCancel.json));
  assert.equal(confirmCancel.json.data.executed, true);
  assert.equal(confirmCancel.json.data.booking.status, 'cancelled');
});

test('Voice Agent Phase 7: All Customer scenarios (English, Urdu script, Roman Urdu, mixed Urdu-English)', async () => {
  const customer = await login('areeba.khan@demo.kaarigar.pk');

  const cases = [
    {
      name: '1. Mujhe electrician chahiye.',
      transcript: 'Mujhe electrician chahiye.',
      locale: 'ur-PK',
      expectCat: 'electrician',
      expectUrdu: true,
    },
    {
      name: '2. Mera AC kharab hai.',
      transcript: 'Mera AC kharab hai.',
      locale: 'ur-PK',
      expectCat: 'ac',
      expectIntent: 'diagnose',
      expectUi: 'open_diagnosis',
      expectUrdu: true,
    },
    {
      name: '3. Bhai plumber bhej do.',
      transcript: 'Bhai plumber bhej do.',
      locale: 'ur-PK',
      expectCat: 'plumber',
      expectUrdu: true,
    },
    {
      name: '5. Mujhe service book karni hai.',
      transcript: 'Mujhe service book karni hai.',
      locale: 'ur-PK',
      expectCat: null,
      expectFollowUp: true,
      expectUrdu: true,
    },
    {
      name: '6. Kal ke liye AC technician chahiye.',
      transcript: 'Kal ke liye AC technician chahiye.',
      locale: 'ur-PK',
      expectCat: 'ac',
      expectDate: true,
      expectUrdu: true,
    },
    {
      name: '8. I need a plumber near my home.',
      transcript: 'I need a plumber near my home.',
      locale: 'en-US',
      expectCat: 'plumber',
      expectUrdu: false,
    },
    {
      name: 'Urdu script: مجھے جی-11 میں پلمبر چاہیے',
      transcript: 'مجھے جی-11 میں پلمبر چاہیے',
      locale: 'ur-PK',
      expectCat: 'plumber',
      expectArea: 'G-11',
      expectUrdu: true,
    },
  ];

  for (const tc of cases) {
    const res = await api('/agent/parse', {
      method: 'POST',
      token: customer.token,
      body: {
        transcript: tc.transcript,
        locale: tc.locale,
        sessionId: `sc_${Date.now()}_${Math.random().toString(16).slice(2, 6)}`,
        resetSession: true,
      },
    });
    assert.equal(res.status, 200, `${tc.name} failed: ${JSON.stringify(res.json)}`);
    const d = res.json.data;
    assert.equal(d.category, tc.expectCat, `${tc.name} category mismatch`);
    if (tc.expectArea) assert.equal(d.area, tc.expectArea, `${tc.name} area mismatch`);
    if (tc.expectIntent) assert.equal(d.intent, tc.expectIntent, `${tc.name} intent mismatch`);
    if (tc.expectUi) assert.equal(d.uiAction?.type, tc.expectUi, `${tc.name} uiAction mismatch`);
    if (tc.expectDate) assert.ok(d.date, `${tc.name} expected extracted future date`);
    if (tc.expectFollowUp) assert.equal(d.needsFollowUp, true, `${tc.name} expected follow-up`);
    if (tc.expectUrdu) {
      assert.match(d.replyText, /[\u0600-\u06FF]/, `${tc.name} expected Urdu reply`);
    } else {
      assert.ok(!/[\u0600-\u06FF]/.test(d.replyText), `${tc.name} expected English reply`);
    }
  }

  // Customer trying worker-only availability command -> safely refused (no availability change)
  const custAvail = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Main apni availability change karna chahta hoon.',
      locale: 'ur-PK',
      resetSession: true,
    },
  });
  assert.equal(custAvail.status, 200);
  assert.equal(custAvail.json.data.intent, 'customer_forbidden_worker_action');
  assert.equal(custAvail.json.data.pendingAction, null);

  // Direct customer attempt to confirm update_availability -> 403 Forbidden
  const custConfirmAvail = await api('/agent/confirm', {
    method: 'POST',
    token: customer.token,
    body: {
      sessionId: custAvail.json.data.sessionId,
      actionType: 'update_availability',
      confirm: true,
      payload: { isAvailable: true },
    },
  });
  assert.equal(custConfirmAvail.status, 403);
});

test('Voice Agent Phase 4: Worker voice commands (schedule, bookings, complete-job guide, availability confirm + RBAC)', async () => {
  const worker = await login('imran.electrician@demo.kaarigar.pk');
  const sessionId = `wk_${Date.now()}`;

  // 1. Worker asks upcoming bookings / schedule
  const sched = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Explain my upcoming bookings and work schedule.',
      locale: 'en-US',
      sessionId,
      resetSession: true,
    },
  });
  assert.equal(sched.status, 200);
  assert.equal(sched.json.data.intent, 'worker_bookings');
  assert.equal(sched.json.data.uiAction?.type, 'open_worker_jobs');
  for (const b of sched.json.data.bookings) {
    assert.equal(b.startCode, null, 'Worker must NEVER receive customer startCode via voice agent');
  }

  // 2. Worker asks how to complete a job
  const guide = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Kaam complete kaise karun?',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(guide.status, 200);
  assert.equal(guide.json.data.intent, 'worker_complete_help');
  assert.match(guide.json.data.replyText, /کوڈ/);

  // 3. Scenario 9: Worker asks "Main apni availability change karna chahta hoon." -> confirmation-gated toggle & restore!
  const origAvailRes = await api('/workers/me/availability', { token: worker.token });
  assert.equal(origAvailRes.status, 200);
  const availObj = origAvailRes.json.data.availability || origAvailRes.json.data;
  const origAvail = availObj.isAvailable;

  const availAsk = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Main apni availability change karna chahta hoon.',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(availAsk.status, 200);
  assert.equal(availAsk.json.data.intent, 'worker_availability');
  if (!availObj.hasActiveJob) {
    assert.equal(availAsk.json.data.pendingAction?.type, 'update_availability');
    const confirmToggle = await api('/agent/confirm', {
      method: 'POST',
      token: worker.token,
      body: {
        sessionId,
        actionType: 'update_availability',
        confirm: true,
        locale: 'ur-PK',
      },
    });
    assert.equal(confirmToggle.status, 200);
    assert.equal(confirmToggle.json.data.executed, true);
    assert.equal(confirmToggle.json.data.availability.isAvailable, !origAvail);

    // Restore original availability cleanly
    await api('/workers/me/availability', {
      method: 'PATCH',
      token: worker.token,
      body: { isAvailable: origAvail },
    });
  }

  // 4. Worker tries customer booking command -> blocked safely + 403 on confirm create_booking!
  const workerTriesCustomer = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: { transcript: 'Bhai plumber bhej do G-10 mein', locale: 'ur-PK', sessionId },
  });
  assert.equal(workerTriesCustomer.status, 200);
  assert.equal(workerTriesCustomer.json.data.intent, 'worker_forbidden_customer_action');
  assert.equal(workerTriesCustomer.json.data.pendingAction, null);

  const workerConfirmCreate = await api('/agent/confirm', {
    method: 'POST',
    token: worker.token,
    body: {
      sessionId,
      actionType: 'create_booking',
      confirm: true,
      payload: { workerId: 'any', address: 'G-10 Islamabad', description: 'Unauthorized' },
    },
  });
  assert.equal(workerConfirmCreate.status, 403);
});
