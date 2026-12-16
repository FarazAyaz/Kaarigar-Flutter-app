const test = require('node:test');
const assert = require('node:assert/strict');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';
const ADMIN_PASS = process.env.SEED_ADMIN_PASSWORD || 'Kaarigar!Admin#2026';

async function api(path, { method = 'GET', token, body } = {}) {
  const headers = {};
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

test('Worker Voice Onboarding: Full Urdu / Roman Urdu / mixed extraction, follow-up questions & DB save', async () => {
  // 1. Register a brand-new worker so demo seed accounts remain untouched
  const suffix = Date.now().toString().slice(-6);
  const email = `voice.worker.${suffix}@test.kaarigar.pk`;
  const reg = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Temp Worker',
      email,
      phone: `0300-5${suffix}`,
      password: 'WorkerPass123',
      role: 'worker',
    },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const workerToken = reg.json.data.token;

  // 2. Partial spoken intro -> must detect missing fields & ask follow-up question
  const partialRes = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token: workerToken,
    body: {
      transcript: 'Mera naam Asif Mehmood hai, main bijli ka kaam karta hoon',
      locale: 'ur-PK',
    },
  });
  assert.equal(partialRes.status, 200, JSON.stringify(partialRes.json));
  const partial = partialRes.json.data;
  assert.equal(partial.fullName, 'Asif Mehmood');
  assert.equal(partial.category, 'electrician');
  assert.equal(partial.isComplete, false);
  assert.ok(partial.missingFields.includes('experienceYears'));
  assert.ok(partial.missingFields.includes('area'));
  assert.ok(partial.missingFields.includes('workingHours'));
  assert.ok(partial.followUpQuestionEn && partial.followUpQuestionUr);
  assert.ok(['ai', 'fallback'].includes(partial.source));
  if (partial.source === 'fallback') {
    assert.equal(partial.usedFallback, true);
    assert.ok(partial.fallbackNoticeEn);
  }

  // 3. Submit follow-up answers (mixed Urdu script + Roman Urdu + English) -> all 7 fields extracted
  const completeRes = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token: workerToken,
    body: {
      transcript: 'Mera naam Asif Mehmood hai, main bijli ka kaam karta hoon',
      answers: [
        'UPS installation aur house wiring karta hoon, ۷ سال کا تجربہ ہے',
        'Saddar Rawalpindi mein subah 9 se shaam 6 baje tak kaam karta hoon, rate 1200 rupay',
      ],
      locale: 'ur-PK',
    },
  });
  assert.equal(completeRes.status, 200, JSON.stringify(completeRes.json));
  const full = completeRes.json.data;
  assert.equal(full.fullName, 'Asif Mehmood');
  assert.equal(full.category, 'electrician');
  assert.equal(full.experienceYears, 7);
  assert.equal(full.city, 'Rawalpindi');
  assert.equal(full.area, 'Saddar');
  assert.equal(full.workingHours, '9:00 AM - 6:00 PM');
  assert.equal(full.rate, 1200);
  assert.ok(full.skills.includes('UPS Installation'));
  assert.ok(full.skills.includes('House Wiring'));
  assert.equal(full.isComplete, true);
  assert.deepEqual(full.missingFields, []);
  assert.ok(full.bioEn.length > 10 && full.bioUr.length > 5);

  // 4. Worker edits and saves confirmed profile to PostgreSQL via PUT /workers/me/profile
  const saveRes = await api('/workers/me/profile', {
    method: 'PUT',
    token: workerToken,
    body: {
      fullName: 'Asif Mehmood Khan',
      category: full.category,
      skills: [...full.skills, 'Ceiling Fan Repair'],
      rate: 1300,
      city: full.city,
      area: full.area,
      workingHours: '8:00 AM - 7:00 PM',
      experienceYears: full.experienceYears,
      bio: 'Senior electrician specializing in UPS, house wiring, and fan repairs in Saddar, Rawalpindi.',
    },
  });
  assert.equal(saveRes.status, 200, JSON.stringify(saveRes.json));
  const saved = saveRes.json.data.profile;
  assert.equal(saved.user.name, 'Asif Mehmood Khan');
  assert.equal(saved.category, 'electrician');
  assert.equal(saved.city, 'Rawalpindi');
  assert.equal(saved.area, 'Saddar');
  assert.equal(saved.workingHours, '8:00 AM - 7:00 PM');
  assert.equal(saved.experienceYears, 7);
  assert.equal(saved.rate, 1300);

  // 5. Re-read from PostgreSQL via GET /workers/me/profile to verify real DB persistence
  const fetchRes = await api('/workers/me/profile', { token: workerToken });
  assert.equal(fetchRes.status, 200);
  assert.equal(fetchRes.json.data.profile.user.name, 'Asif Mehmood Khan');
  assert.equal(fetchRes.json.data.profile.city, 'Rawalpindi');
  assert.equal(fetchRes.json.data.profile.workingHours, '8:00 AM - 7:00 PM');
  assert.equal(fetchRes.json.data.profile.experienceYears, 7);
  assert.equal(fetchRes.json.data.profile.isVerified, false);

  // 6. Invalid inputs rejected with 400
  const emptyExtract = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token: workerToken,
    body: { transcript: '   ', answers: [] },
  });
  assert.equal(emptyExtract.status, 400);

  const invalidSave = await api('/workers/me/profile', {
    method: 'PUT',
    token: workerToken,
    body: {
      category: 'electrician',
      skills: [], // invalid: min 1 skill
      rate: 50, // invalid: min 200 PKR
      area: 'Saddar',
    },
  });
  assert.equal(invalidSave.status, 400);
});

test('Worker Voice Onboarding RBAC: Customer & Admin blocked (403) while their own permissions stay intact', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const admin = await login('admin@kaarigar.pk', ADMIN_PASS);

  // Unauthenticated -> 401
  const noAuth = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    body: { transcript: 'Mera naam Ali hai' },
  });
  assert.equal(noAuth.status, 401);

  // Customer blocked on worker onboarding & worker profile save -> 403
  const custVoice = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token: customer.token,
    body: { transcript: 'Mera naam Sara hai electrician hoon' },
  });
  assert.equal(custVoice.status, 403);

  const custProfile = await api('/workers/me/profile', {
    method: 'PUT',
    token: customer.token,
    body: {
      category: 'electrician',
      skills: ['Wiring'],
      rate: 1000,
      area: 'G-10',
    },
  });
  assert.equal(custProfile.status, 403);

  // Admin blocked on worker-only profile endpoints -> 403
  const adminVoice = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token: admin.token,
    body: { transcript: 'Admin test' },
  });
  assert.equal(adminVoice.status, 403);

  // Existing customer and admin permissions remain unchanged (200 OK)
  const custBookings = await api('/bookings/me', { token: customer.token });
  assert.equal(custBookings.status, 200);

  const adminStats = await api('/admin/stats', { token: admin.token });
  assert.equal(adminStats.status, 200);
});
