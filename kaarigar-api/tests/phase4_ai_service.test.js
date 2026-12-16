const test = require('node:test');
const assert = require('node:assert/strict');
const fallback = require('../src/services/ai/fallbackProvider');
const { clampFairPrice } = require('../src/services/ai/fairPrice');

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

async function login(email) {
  const { status, json } = await api('/auth/login', {
    method: 'POST',
    body: { email, password: DEMO_PASS },
  });
  assert.equal(status, 200, `Login failed: ${JSON.stringify(json)}`);
  return json.data;
}

test('Phase 4 Unit: Fallback provider & fairPrice clamping', () => {
  const diag = fallback.diagnose({
    text: 'AC chal raha hai lekin thandi hawa nahi aa rahi aur paani tapak raha hai',
  });
  assert.equal(diag.category, 'ac');
  assert.equal(diag.currency, 'PKR');
  assert.ok(diag.priceMin >= 1500 && diag.priceMax <= 5000);
  assert.equal(diag.source, 'fallback');

  const clamped = clampFairPrice('electrician', 'ceiling fan noise', 10, 999999);
  assert.ok(clamped.priceMin >= 400);
  assert.ok(clamped.priceMax <= 5000);

  const prof = fallback.extractWorkerProfile({
    transcript: 'Mera naam Asif hai, 7 saal se bijli ka kaam karta hoon G-11 mein',
  });
  assert.equal(prof.category, 'electrician');
  assert.equal(prof.experienceYears, 7);
  assert.equal(prof.area, 'G-11');

  const abusive = fallback.analyzeReview({
    comment: 'Total scammer and chor worker!',
    rating: 1,
  });
  assert.ok(abusive.flags.some((f) => f.type === 'abusive_voice'));
});

test('Phase 4 Live API: /ai/diagnose (with cache), /ai/translate, /ai/worker-profile-from-voice, /workers/:id/review-summary, /ai/worker-job-line, and /agent/parse (6 trades)', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk');

  // 1. Diagnose + cache hit check
  const d1 = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: { text: 'AC not cooling and leaking water inside room', locale: 'en' },
  });
  assert.equal(d1.status, 200, JSON.stringify(d1.json));
  assert.equal(d1.json.data.category, 'ac');
  assert.equal(d1.json.data.currency, 'PKR');
  assert.ok(['ai', 'fallback'].includes(d1.json.data.source));

  const d2 = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: { text: 'AC not cooling and leaking water inside room', locale: 'en' },
  });
  assert.equal(d2.status, 200);
  assert.equal(d2.json.data.cached, true, 'Second identical call should hit AiCache');

  // 2. Translate
  const tr = await api('/ai/translate', {
    method: 'POST',
    token: customer.token,
    body: { text: 'On my way', from: 'en', to: 'ur' },
  });
  assert.equal(tr.status, 200, JSON.stringify(tr.json));
  assert.ok(tr.json.data.translatedText, 'Expected translated Urdu text');

  // 3. Worker profile from voice (worker-role authorized)
  const worker = await login('imran.electrician@demo.kaarigar.pk');
  const wp = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token: worker.token,
    body: {
      transcript: 'Mera naam Kamran hai, 9 saal se AC ka kaam karta hoon F-10 mein',
    },
  });
  assert.equal(wp.status, 200, JSON.stringify(wp.json));
  assert.equal(wp.json.data.category, 'ac');
  assert.equal(wp.json.data.experienceYears, 9);
  assert.equal(wp.json.data.area, 'F-10');

  // 4. Worker review summary & job line
  const workersRes = await api('/workers?category=ac');
  const firstAc = workersRes.json.data.workers[0];
  assert.ok(firstAc);

  const sumRes = await api(`/workers/${firstAc.id}/review-summary`);
  assert.equal(sumRes.status, 200, JSON.stringify(sumRes.json));
  assert.ok(typeof sumRes.json.data.summary === 'string' && sumRes.json.data.summary.length > 5);

  const jobLineRes = await api('/ai/worker-job-line', {
    method: 'POST',
    token: customer.token,
    body: { workerId: firstAc.id },
  });
  assert.equal(jobLineRes.status, 200, JSON.stringify(jobLineRes.json));
  assert.ok(typeof jobLineRes.json.data.line === 'string' && jobLineRes.json.data.line.length > 5);

  // 5. /agent/parse supporting AC & Mechanic + intent
  const parseAc = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: { transcript: 'G-10 mein inverter AC gas refill chahiye kal subah 11 baje', locale: 'en-US' },
  });
  assert.equal(parseAc.status, 200, JSON.stringify(parseAc.json));
  assert.equal(parseAc.json.data.category, 'ac');
  assert.equal(parseAc.json.data.area, 'G-10');
  assert.ok(['book', 'search', 'diagnose'].includes(parseAc.json.data.intent));

  const parseMech = await api('/agent/parse', {
    method: 'POST',
    token: customer.token,
    body: { transcript: 'My car battery is dead in F-8 need a mechanic now', locale: 'en-US' },
  });
  assert.equal(parseMech.status, 200, JSON.stringify(parseMech.json));
  assert.equal(parseMech.json.data.category, 'mechanic');
  assert.equal(parseMech.json.data.area, 'F-8');
});
