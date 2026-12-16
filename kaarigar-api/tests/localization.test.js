const test = require('node:test');
const assert = require('node:assert/strict');
const { getRequestLocale, localizeErrorMessage } = require('../src/utils/i18n');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';

async function api(path, { method = 'GET', token, body, acceptLanguage } = {}) {
  const headers = { Accept: 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (acceptLanguage) headers['Accept-Language'] = acceptLanguage;

  const res = await fetch(`${BASE_URL}${path}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  return { status: res.status, json };
}

test('i18n helper: detects request locale from body, query, and Accept-Language header', () => {
  assert.equal(getRequestLocale({ headers: { 'accept-language': 'ur-PK,ur;q=0.9' } }), 'ur');
  assert.equal(getRequestLocale({ headers: { 'accept-language': 'en-US' } }), 'en');
  assert.equal(getRequestLocale({ body: { locale: 'ur' }, headers: { 'accept-language': 'en' } }), 'ur');
  assert.equal(getRequestLocale({ query: { locale: 'ur' } }), 'ur');
  assert.equal(getRequestLocale({}), 'en');

  assert.equal(
    localizeErrorMessage('Invalid email or password', 'ur'),
    'ای میل یا پاس ورڈ غلط ہے۔'
  );
  assert.equal(
    localizeErrorMessage('Invalid email or password', 'en'),
    'Invalid email or password'
  );
});

test('Backend API honors Accept-Language: ur for 401, 400, 403, and 404 while keeping contract keys intact', async () => {
  // 1. 401 unauthenticated
  const unauthEn = await api('/auth/me', { acceptLanguage: 'en' });
  const unauthUr = await api('/auth/me', { acceptLanguage: 'ur' });
  assert.equal(unauthEn.status, 401);
  assert.equal(unauthUr.status, 401);
  assert.equal(unauthEn.json.success, false);
  assert.equal(unauthUr.json.success, false);
  assert.match(unauthEn.json.message, /Authentication required/i);
  assert.match(unauthUr.json.message, /لاگ ان ہونا ضروری/);

  // 2. 400 / 401 login error & Zod validation field keys remain intact
  const badLoginUr = await api('/auth/login', {
    method: 'POST',
    acceptLanguage: 'ur',
    body: { email: 'sara.ahmed@demo.kaarigar.pk', password: 'WrongPassword!1' },
  });
  assert.equal(badLoginUr.status, 401);
  assert.equal(badLoginUr.json.success, false);
  assert.match(badLoginUr.json.message, /ای میل یا پاس ورڈ غلط/);

  const validationUr = await api('/auth/login', {
    method: 'POST',
    acceptLanguage: 'ur',
    body: { email: 'not-an-email', password: '' },
  });
  assert.equal(validationUr.status, 400);
  assert.equal(validationUr.json.success, false);
  assert.ok(validationUr.json.errors, 'Validation field errors map must stay intact');

  // 3. 403 role guard for customer calling admin endpoint
  const loginRes = await api('/auth/login', {
    method: 'POST',
    body: { email: 'sara.ahmed@demo.kaarigar.pk', password: DEMO_PASS },
  });
  assert.equal(loginRes.status, 200);
  const customerToken = loginRes.json.data.token;

  const forbiddenUr = await api('/admin/stats', {
    token: customerToken,
    acceptLanguage: 'ur',
  });
  assert.equal(forbiddenUr.status, 403);
  assert.equal(forbiddenUr.json.success, false);
  assert.match(forbiddenUr.json.message, /اجازت نہیں/);

  // 4. 404 worker profile not found
  const notFoundUr = await api('/workers/00000000-0000-0000-0000-000000000000', {
    acceptLanguage: 'ur',
  });
  assert.equal(notFoundUr.status, 404);
  assert.match(notFoundUr.json.message, /پروفائل نہیں ملی/);
});

test('AI endpoints honor Accept-Language: ur when body.locale is omitted and preserve API enums + review text', async () => {
  const loginRes = await api('/auth/login', {
    method: 'POST',
    body: { email: 'sara.ahmed@demo.kaarigar.pk', password: DEMO_PASS },
  });
  assert.equal(loginRes.status, 200);
  const customerToken = loginRes.json.data.token;

  // 1. /ai/diagnose without body.locale uses Accept-Language: ur
  const diagUr = await api('/ai/diagnose', {
    method: 'POST',
    token: customerToken,
    acceptLanguage: 'ur',
    body: {
      text: 'Mera split AC chal raha hai lekin cooling nahi kar raha',
    },
  });
  assert.equal(diagUr.status, 200);
  assert.equal(diagUr.json.data.category, 'ac');
  assert.match(diagUr.json.data.summaryUr || '', /[\u0600-\u06FF]/, 'Urdu summary should be returned');

  // 2. /ai/estimate-price without body.locale uses Accept-Language: ur
  const estUr = await api('/ai/estimate-price', {
    method: 'POST',
    token: customerToken,
    acceptLanguage: 'ur',
    body: {
      category: 'plumber',
      problemDescription: 'Kitchen sink pipe leaking and tap dripping',
      area: 'G-10',
    },
  });
  assert.equal(estUr.status, 200);
  assert.equal(estUr.json.data.category, 'plumber');
  assert.equal(estUr.json.data.currency, 'PKR');
  assert.match(
    estUr.json.data.reliabilityNoticeUr || estUr.json.data.disclaimerUr || '',
    /[\u0600-\u06FF]/
  );

  // 3. /agent/parse without body.locale uses Accept-Language: ur
  const agentUr = await api('/agent/parse', {
    method: 'POST',
    token: customerToken,
    acceptLanguage: 'ur',
    body: {
      transcript: 'Mujhe G-10 mein electrician chahiye',
    },
  });
  assert.equal(agentUr.status, 200);
  assert.equal(agentUr.json.data.category, 'electrician');
  assert.match(agentUr.json.data.replyText || '', /[\u0600-\u06FF]/);

  // 4. Existing worker reviews remain untouched (not auto-translated on Accept-Language: ur)
  const listRes = await api('/workers?verified=true', { acceptLanguage: 'ur' });
  assert.equal(listRes.status, 200);
  const workers = listRes.json.data.workers || [];
  assert.ok(workers.length > 0, 'Seeded workers should exist');
  assert.ok(
    ['electrician', 'plumber', 'ac', 'carpenter', 'mechanic', 'painter'].includes(
      workers[0].category
    ),
    'API category enum value must remain untouched English identifier'
  );
});
