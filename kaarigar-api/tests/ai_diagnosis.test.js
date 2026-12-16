const test = require('node:test');
const assert = require('node:assert/strict');
const {
  buildRuleBasedDiagnosis,
  detectSafetyHazard,
  applySafetyOverride,
} = require('../src/services/ai/diagnosisEngine');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';
const ADMIN_PASS = process.env.SEED_ADMIN_PASSWORD || 'Kaarigar!Admin#2026';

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

test('AI Diagnosis Unit: detects all 6 service categories in Urdu, Roman Urdu, English, and mixed language', () => {
  const cases = [
    {
      label: 'AC (Roman Urdu + English mixed)',
      text: 'Mera inverter AC chal raha hai lekin cooling nahi kar raha',
      expectedCategory: 'ac',
    },
    {
      label: 'Plumber (Urdu script)',
      text: 'کچن کے پائپ سے پانی لیک ہو رہا ہے',
      expectedCategory: 'plumber',
    },
    {
      label: 'Electrician (English)',
      text: 'Electricity keeps tripping whenever we turn on the room switch',
      expectedCategory: 'electrician',
    },
    {
      label: 'Carpenter (Roman Urdu)',
      text: 'Kamray ka darwaza band nahi ho raha aur lock jam hai',
      expectedCategory: 'carpenter',
    },
    {
      label: 'Mechanic (Mixed)',
      text: 'Meri car start nahi ho rahi battery dead lag rahi hai',
      expectedCategory: 'mechanic',
    },
    {
      label: 'Painter (English + Urdu)',
      text: 'Wall paint peeling and plaster dampness in bedroom',
      expectedCategory: 'painter',
    },
  ];

  for (const tc of cases) {
    const res = buildRuleBasedDiagnosis({ text: tc.text, locale: 'en' });
    assert.equal(res.category, tc.expectedCategory, `${tc.label}: wrong category`);
    assert.equal(res.usedFallback, true);
    assert.equal(res.source, 'fallback');
    assert.ok(res.fallbackNoticeEn && res.fallbackNoticeEn.length > 10);
    assert.ok(res.possibleCausesEn.length >= 2, `${tc.label}: missing causes`);
    assert.ok(res.possibleCausesUr.length >= 2, `${tc.label}: missing Urdu causes`);
    assert.ok(res.safeBasicChecksEn.length >= 2, `${tc.label}: missing safe checks`);
    assert.ok(res.professionalTasksEn.length >= 2, `${tc.label}: missing pro tasks`);
    assert.equal(res.requiresProfessionalInspection, true);
    assert.equal(res.safetyAlert.isDangerous, false);
    assert.ok(res.disclaimerEn.toLowerCase().includes('not a guaranteed diagnosis'));
  }
});

test('AI Diagnosis Unit: asks follow-up question for vague input and refines after answer', () => {
  const vague = buildRuleBasedDiagnosis({
    text: 'Ghar mein masla aa gaya hai',
    locale: 'ur',
  });
  assert.equal(vague.needsFollowUp, true);
  assert.ok(vague.followUpQuestions.length >= 1);
  assert.ok(vague.followUpQuestions[0].questionUr.length > 5);
  assert.ok(vague.followUpQuestions[0].quickAnswersUr.length >= 3);

  const refined = buildRuleBasedDiagnosis({
    text: 'Ghar mein masla aa gaya hai',
    answers: ['AC cooling nahi kar raha aur ice jam rahi hai'],
    locale: 'ur',
  });
  assert.equal(refined.category, 'ac');
  assert.equal(refined.needsFollowUp, false);
});

test('AI Diagnosis Unit: enforces safety alerts for gas leaks, electrical fires/shocks, and strips unsafe DIY instructions', () => {
  const gasHazard = buildRuleBasedDiagnosis({
    text: 'Kitchen mein gas ki boo aa rahi hai shayad gas leak hai',
    locale: 'en',
  });
  assert.equal(gasHazard.safetyAlert.isDangerous, true);
  assert.equal(gasHazard.safetyAlert.hazardType, 'gas_leak');
  assert.ok(gasHazard.safetyAlert.emergencyNumbers.some((n) => n.includes('1199')));
  assert.ok(gasHazard.safetyAlert.emergencyNumbers.some((n) => n.includes('1122')));
  assert.equal(gasHazard.safeBasicChecksEn.length, 0, 'Must hide DIY checks on emergency');
  assert.equal(gasHazard.safeBasicChecksUr.length, 0);

  const shockHazard = detectSafetyHazard('Main breaker board se chingari aur dhuan nikal raha hai');
  assert.equal(shockHazard.isDangerous, true);
  assert.equal(shockHazard.hazardType, 'electrical_fire_shock');
  assert.ok(shockHazard.emergencyNumbers.some((n) => n.includes('16')));

  // Post-LLM safety override must strip dangerous DIY instructions even for non-emergency input
  const mockedUnsafeLlmOutput = {
    category: 'electrician',
    urgencySuggestion: 'today',
    issueTitle: 'Socket issue',
    issueTitleEn: 'Socket issue',
    issueTitleUr: 'سوئچ کا مسئلہ',
    explanation: 'Possible wiring issue',
    summaryEn: 'Possible wiring issue',
    summaryUr: 'وائرنگ کا مسئلہ',
    urduBrief: 'وائرنگ کا مسئلہ',
    safeBasicChecksEn: [
      'Unplug appliances from the affected room.',
      'Open the electrical panel and tighten the breaker.',
      'Touch bare wire carefully to test.',
    ],
    safeBasicChecksUr: ['بھاری آلات کے پلگ نکال دیں۔'],
    locale: 'en',
  };
  const sanitized = applySafetyOverride(mockedUnsafeLlmOutput, 'Room light flickering');
  assert.equal(sanitized.safeBasicChecksEn.length, 1);
  assert.equal(sanitized.safeBasicChecksEn[0], 'Unplug appliances from the affected room.');
});

test('AI Diagnosis API: auth/RBAC, validation, follow-ups, safety alerts, fallback, and worker search handoff', async () => {
  // 1. Unauthenticated -> 401
  const noAuth = await api('/ai/diagnose', {
    method: 'POST',
    body: { text: 'AC not cooling' },
  });
  assert.equal(noAuth.status, 401);

  // 2. Worker role -> 403
  const worker = await login('imran.electrician@demo.kaarigar.pk');
  const workerRes = await api('/ai/diagnose', {
    method: 'POST',
    token: worker.token,
    body: { text: 'AC not cooling' },
  });
  assert.equal(workerRes.status, 403);

  // 3. Customer role: empty input -> 400
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const emptyRes = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: { text: '   ' },
  });
  assert.equal(emptyRes.status, 400);

  // 4. Customer: vague input triggers follow-up question
  const vagueRes = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: { text: 'Need help with AC', categoryHint: 'ac', locale: 'en' },
  });
  assert.equal(vagueRes.status, 200);
  assert.equal(vagueRes.json.data.category, 'ac');
  assert.equal(vagueRes.json.data.needsFollowUp, true);
  assert.ok(vagueRes.json.data.followUpQuestions.length >= 1);
  assert.equal(vagueRes.json.data.usedFallback, true);

  // 5. Customer: follow-up answer refines diagnosis
  const refinedRes = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: {
      text: 'Need help with AC',
      categoryHint: 'ac',
      answers: ['Not cooling and blowing warm air'],
      locale: 'en',
    },
  });
  assert.equal(refinedRes.status, 200);
  assert.equal(refinedRes.json.data.category, 'ac');
  assert.equal(refinedRes.json.data.needsFollowUp, false);
  assert.ok(refinedRes.json.data.possibleCausesEn.length >= 2);
  assert.ok(refinedRes.json.data.safeBasicChecksEn.length >= 2);
  assert.ok(refinedRes.json.data.professionalTasksEn.length >= 2);

  // 6. Customer: dangerous gas leak returns immediate emergency safety alert
  const gasRes = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: { text: 'گیس کی بو آ رہی ہے کچن میں گیس لیک ہے', locale: 'ur' },
  });
  assert.equal(gasRes.status, 200);
  assert.equal(gasRes.json.data.safetyAlert.isDangerous, true);
  assert.equal(gasRes.json.data.safetyAlert.hazardType, 'gas_leak');
  assert.equal(gasRes.json.data.safeBasicChecksEn.length, 0);

  // 7. Existing worker search integration using recommended category
  const workersRes = await api(
    `/workers?category=${encodeURIComponent(refinedRes.json.data.category)}&verified=true`
  );
  assert.equal(workersRes.status, 200);
  assert.ok(Array.isArray(workersRes.json.data.workers));
  assert.ok(workersRes.json.data.workers.length >= 1, 'Expected verified AC workers in seed DB');

  // 8. Admin role is also permitted (200)
  const admin = await login('admin@kaarigar.pk', ADMIN_PASS);
  const adminRes = await api('/ai/diagnose', {
    method: 'POST',
    token: admin.token,
    body: { text: 'Water leaking under bathroom sink', locale: 'en' },
  });
  assert.equal(adminRes.status, 200);
  assert.equal(adminRes.json.data.category, 'plumber');
});
