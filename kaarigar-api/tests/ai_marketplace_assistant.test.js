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
  const json = await res.json().catch(() => ({}));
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

test('Marketplace Assistant (Customer): verified search by city/area, AI diagnosis + explain, fair price estimate, booking status & app help across EN/UR/Roman Urdu', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk');

  // 1. Pure verified worker directory search by city & area (English)
  const s1 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Show me verified electricians in Islamabad G-10',
      locale: 'en-US',
      resetSession: true,
    },
  });
  assert.equal(s1.status, 200, JSON.stringify(s1.json));
  assert.equal(s1.json.data.toolUsed, 'search_workers');
  assert.ok(s1.json.data.workers.length >= 1, 'Expected real verified electricians');
  assert.ok(s1.json.data.workers.every((w) => w.isVerified === true));
  assert.equal(s1.json.data.city, 'Islamabad');
  assert.equal(s1.json.data.area, 'G-10');
  const sessionId = s1.json.data.sessionId;
  // Ensure no private worker info leaks
  const rawWorkersJson = JSON.stringify(s1.json.data.workers);
  assert.ok(!rawWorkersJson.includes('passwordHash'));
  assert.ok(!rawWorkersJson.includes('cnicNumber'));

  // 2. Problem description triggers real AI Diagnosis (Roman Urdu)
  const d1 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Mera split AC chal raha hai lekin thanda nahi kar raha',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(d1.status, 200);
  assert.equal(d1.json.data.toolUsed, 'ai_diagnose');
  assert.equal(d1.json.data.category, 'ac');
  assert.ok(d1.json.data.diagnosis, 'Expected structured diagnosis payload');
  assert.ok(d1.json.data.diagnosis.possibleCausesUr.length >= 1);

  // 3. Understand AI Diagnosis results (follow-up question in same session)
  const d2 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Explain my diagnosis results',
      locale: 'en-US',
      sessionId,
    },
  });
  assert.equal(d2.status, 200);
  assert.equal(d2.json.data.toolUsed, 'explain_diagnosis');
  assert.ok(d2.json.data.diagnosis);
  assert.match(d2.json.data.replyText, /preliminary/i);

  // 4. Fair Price Estimation integration in same conversation (Mixed Urdu-English)
  const p1 = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'Is AC repair par kitna kharcha aayega?',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(p1.status, 200, JSON.stringify(p1.json));
  assert.equal(p1.json.data.toolUsed, 'estimate_fair_price');
  assert.ok(p1.json.data.priceEstimate);
  assert.equal(p1.json.data.priceEstimate.canEstimate, true);
  assert.equal(p1.json.data.priceEstimate.currency, 'PKR');
  assert.ok(
    p1.json.data.priceEstimate.minPrice < p1.json.data.priceEstimate.maxPrice
  );

  // 5. Understand existing bookings & stages (Urdu script)
  const bExplain = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'بکنگ اسٹیٹس کا مطلب اور اسٹارٹ کوڈ کیا ہے؟',
      locale: 'ur-PK',
      sessionId,
    },
  });
  assert.equal(bExplain.status, 200);
  assert.equal(bExplain.json.data.toolUsed, 'explain_customer_bookings');
  assert.ok(/[\u0600-\u06FF]/.test(bExplain.json.data.replyText));

  // 6. App navigation & usage help
  const helpRes = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: {
      transcript: 'How do I use Kaarigar?',
      locale: 'en-US',
      sessionId,
    },
  });
  assert.equal(helpRes.status, 200);
  assert.equal(helpRes.json.data.toolUsed, 'app_help');
});

test('Marketplace Assistant (Worker): bookings, status guide, availability confirmation, profile/verification status & privacy', async () => {
  const worker = await login('imran.electrician@demo.kaarigar.pk');

  // 1. Worker views own bookings (never leaks customer startCode or email)
  const wb = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'میرے آنے والے کام بتاؤ',
      locale: 'ur-PK',
      resetSession: true,
    },
  });
  assert.equal(wb.status, 200);
  assert.equal(wb.json.data.role, 'worker');
  assert.equal(wb.json.data.toolUsed, 'get_worker_bookings');
  for (const b of wb.json.data.bookings) {
    assert.equal(b.startCode, null, 'Must NEVER leak startCode to worker');
  }
  const sid = wb.json.data.sessionId;

  // 2. Worker asks about profile & CNIC verification status
  const wp = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Check my worker profile and verification status',
      locale: 'en-US',
      sessionId: sid,
    },
  });
  assert.equal(wp.status, 200, JSON.stringify(wp.json));
  assert.equal(wp.json.data.toolUsed, 'get_worker_profile_verification');
  assert.ok(wp.json.data.workerProfileSummary);
  assert.equal(wp.json.data.workerProfileSummary.category, 'electrician');
  const wpRaw = JSON.stringify(wp.json.data);
  assert.ok(!/\d{5}-\d{7}-\d/.test(wpRaw), 'Must never expose raw CNIC in chat');
  assert.ok(!wpRaw.includes('/verification/documents/'));

  // 3. Worker understands booking statuses
  const ws = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Explain booking statuses',
      locale: 'en-US',
      sessionId: sid,
    },
  });
  assert.equal(ws.status, 200);
  assert.equal(ws.json.data.toolUsed, 'explain_worker_booking_statuses');

  // 4. Worker job completion guidance
  const wc = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Kaam mukammal kaise karoon?',
      locale: 'ur-PK',
      sessionId: sid,
    },
  });
  assert.equal(wc.status, 200);
  assert.equal(wc.json.data.toolUsed, 'worker_complete_help');
});

test('Marketplace Assistant Security: 401 auth, cross-role guards, session isolation & confirmation ownership recheck', async () => {
  // 1. Unauthenticated -> 401
  const unauth = await api('/agent/parse', {
    method: 'POST',
    body: { transcript: 'Find plumber' },
  });
  assert.equal(unauth.status, 401);

  const customerA = await login('sara.ahmed@demo.kaarigar.pk');
  const customerB = await login('areeba.khan@demo.kaarigar.pk');
  const worker = await login('imran.electrician@demo.kaarigar.pk');

  // 2. Customer blocked from worker profile/verification & worker availability confirm
  const custWorkerQuery = await api('/agent/parse', {
    method: 'POST',
    token: customerA.token,
    body: { transcript: 'Check my CNIC verification status', locale: 'en-US' },
  });
  assert.equal(custWorkerQuery.status, 200);
  assert.equal(custWorkerQuery.json.data.intent, 'customer_forbidden_worker_action');

  const custAvailConfirm = await api('/agent/confirm', {
    method: 'POST',
    token: customerA.token,
    body: {
      sessionId: custWorkerQuery.json.data.sessionId,
      actionType: 'update_availability',
      confirm: true,
      payload: { isAvailable: true },
    },
  });
  assert.equal(custAvailConfirm.status, 403);

  // 3. Worker blocked from customer price estimate, diagnosis & booking confirm
  const workerPriceQuery = await api('/agent/parse', {
    method: 'POST',
    token: worker.token,
    body: { transcript: 'Estimate fair price for AC repair', locale: 'en-US' },
  });
  assert.equal(workerPriceQuery.status, 200);
  assert.equal(workerPriceQuery.json.data.intent, 'worker_forbidden_customer_action');

  const workerBookConfirm = await api('/agent/confirm', {
    method: 'POST',
    token: worker.token,
    body: {
      sessionId: workerPriceQuery.json.data.sessionId,
      actionType: 'create_booking',
      confirm: true,
      payload: {
        workerId: '00000000-0000-0000-0000-000000000000',
        address: 'House 1, G-10, Islamabad',
        description: 'Unauthorized worker booking attempt',
      },
    },
  });
  assert.equal(workerBookConfirm.status, 403);

  // 4. Session isolation: Customer B sending Customer A's sessionId gets an empty isolated session
  const turnA = await api('/agent/parse', {
    method: 'POST',
    token: customerA.token,
    body: {
      transcript: 'Mujhe G-10 mein carpenter chahiye',
      locale: 'ur-PK',
      resetSession: true,
    },
  });
  assert.equal(turnA.status, 200);
  const sharedSid = turnA.json.data.sessionId;
  assert.equal(turnA.json.data.category, 'carpenter');

  const turnB = await api('/agent/parse', {
    method: 'POST',
    token: customerB.token,
    body: {
      transcript: 'How do I use Kaarigar?',
      locale: 'en-US',
      sessionId: sharedSid,
    },
  });
  assert.equal(turnB.status, 200);
  assert.equal(
    turnB.json.data.messages.length,
    2,
    'Customer B must NEVER inherit Customer A conversation history'
  );
  assert.equal(turnB.json.data.category, null);
});
