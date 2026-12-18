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

test('Worker Voice Onboarding: English, Roman Urdu, Urdu script, Peshawar multi-field & phone persistence reload', async () => {
  const suffix = Date.now().toString().slice(-6);
  const email = `imran.peshawar.${suffix}@test.kaarigar.pk`;
  const initialPhone = `0311-5${suffix}`;
  const updatedPhone = `0312-6${suffix}`;

  const reg = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Initial Name',
      email,
      phone: initialPhone,
      password: 'WorkerPass123',
      role: 'worker',
    },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const token = reg.json.data.token;

  // Scenario A: Natural English multi-field speech (Peshawar plumber)
  const enRes = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token,
    body: {
      transcript:
        'I am Imran Malik. I am a plumber from Peshawar. I have 5 years of experience. I can repair water pipes, taps and water motors. My starting rate is 1000 rupees.',
      locale: 'en-US',
    },
  });
  assert.equal(enRes.status, 200, JSON.stringify(enRes.json));
  const en = enRes.json.data;
  assert.equal(en.fullName, 'Imran Malik');
  assert.equal(en.category, 'plumber');
  assert.equal(en.city, 'Peshawar');
  assert.equal(en.experienceYears, 5);
  assert.equal(en.rate, 1000);
  assert.equal(en.rateExtracted, true);
  assert.ok(en.skills.includes('Pipe Leak Repair'));
  assert.ok(en.skills.includes('Sanitary Fitting'));
  assert.ok(en.skills.includes('Water Motor Repair'));
  // Already extracted fields must NOT be in missingFields; area prompt references Peshawar
  assert.ok(!en.missingFields.includes('fullName'));
  assert.ok(!en.missingFields.includes('category'));
  assert.ok(!en.missingFields.includes('experienceYears'));
  assert.ok(!en.missingFields.includes('skills'));
  assert.ok(en.followUpQuestionEn.includes('Peshawar'));

  // Scenario B: Follow-up answers fill remaining area + hours + phone -> complete without re-asking
  const followUpRes = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token,
    body: {
      transcript:
        'I am Imran Malik. I am a plumber from Peshawar. I have 5 years of experience. I can repair water pipes, taps and water motors. My starting rate is 1000 rupees.',
      answers: [`Hayatabad, 9 AM to 6 PM, my phone is ${updatedPhone}`],
      locale: 'en-US',
    },
  });
  assert.equal(followUpRes.status, 200, JSON.stringify(followUpRes.json));
  const merged = followUpRes.json.data;
  assert.equal(merged.fullName, 'Imran Malik');
  assert.equal(merged.city, 'Peshawar');
  assert.equal(merged.area, 'Hayatabad');
  assert.equal(merged.workingHours, '9:00 AM - 6:00 PM');
  assert.equal(merged.phone, `+92${updatedPhone.replace(/-/g, '').slice(1)}`);
  assert.equal(merged.isComplete, true);
  assert.deepEqual(merged.missingFields, []);

  // Scenario C: Roman Urdu natural speech
  const romanRes = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token,
    body: {
      transcript:
        'mera naam Imran Malik hai, main Peshawar mein rehta hoon aur mujhe plumbing ka 5 saal ka experience hai.',
      locale: 'ur-PK',
    },
  });
  assert.equal(romanRes.status, 200, JSON.stringify(romanRes.json));
  const roman = romanRes.json.data;
  assert.equal(roman.fullName, 'Imran Malik');
  assert.equal(roman.category, 'plumber');
  assert.equal(roman.city, 'Peshawar');
  assert.equal(roman.experienceYears, 5);
  assert.equal(roman.isComplete, false);
  assert.ok(!roman.missingFields.includes('fullName'));
  assert.ok(!roman.missingFields.includes('category'));
  assert.ok(!roman.missingFields.includes('experienceYears'));

  // Scenario D: Urdu script natural speech (Lahore AC technician)
  const urduRes = await api('/ai/worker-profile-from-voice', {
    method: 'POST',
    token,
    body: {
      transcript:
        'میرا نام بلال احمد ہے، میں لاہور گلبرگ میں اے سی ٹیکنیشن ہوں، ۶ سال کا تجربہ ہے، اے سی سروس اور گیس ریفل کرتا ہوں، صبح 9 سے شام 6 بجے تک، ریٹ 1500 روپے',
      locale: 'ur-PK',
    },
  });
  assert.equal(urduRes.status, 200, JSON.stringify(urduRes.json));
  const urdu = urduRes.json.data;
  assert.equal(urdu.fullName, 'بلال احمد');
  assert.equal(urdu.category, 'ac');
  assert.equal(urdu.city, 'Lahore');
  assert.equal(urdu.area, 'Gulberg');
  assert.equal(urdu.experienceYears, 6);
  assert.equal(urdu.workingHours, '9:00 AM - 6:00 PM');
  assert.equal(urdu.rate, 1500);
  assert.equal(urdu.isComplete, true);

  // Scenario E: Save confirmed & manually edited profile + phone to PostgreSQL, then reload
  const saveRes = await api('/workers/me/profile', {
    method: 'PUT',
    token,
    body: {
      fullName: 'Imran Malik',
      phone: updatedPhone,
      category: 'plumber',
      skills: merged.skills,
      rate: 1000,
      city: 'Peshawar',
      area: 'Hayatabad',
      workingHours: '9:00 AM - 6:00 PM',
      experienceYears: 5,
      bio: 'Experienced plumber in Hayatabad, Peshawar repairing water pipes, taps and water motors.',
    },
  });
  assert.equal(saveRes.status, 200, JSON.stringify(saveRes.json));
  const expectedNormalizedPhone = `+92${updatedPhone.replace(/-/g, '').slice(1)}`;
  assert.equal(saveRes.json.data.profile.user.name, 'Imran Malik');
  assert.equal(saveRes.json.data.profile.user.phone, expectedNormalizedPhone);
  assert.equal(saveRes.json.data.profile.city, 'Peshawar');
  assert.equal(saveRes.json.data.profile.area, 'Hayatabad');

  // Reload from PostgreSQL via GET /workers/me/profile AND GET /auth/me
  const reloadProfile = await api('/workers/me/profile', { token });
  assert.equal(reloadProfile.status, 200);
  const p = reloadProfile.json.data.profile;
  assert.equal(p.user.name, 'Imran Malik');
  assert.equal(p.user.phone, expectedNormalizedPhone);
  assert.equal(p.category, 'plumber');
  assert.equal(p.city, 'Peshawar');
  assert.equal(p.area, 'Hayatabad');
  assert.equal(p.experienceYears, 5);
  assert.equal(p.rate, 1000);
  assert.equal(p.workingHours, '9:00 AM - 6:00 PM');
  assert.ok(p.skills.includes('Pipe Leak Repair'));
  assert.ok(p.skills.includes('Water Motor Repair'));

  const reloadMe = await api('/auth/me', { token });
  assert.equal(reloadMe.status, 200);
  assert.equal(reloadMe.json.data.user.name, 'Imran Malik');
  assert.equal(reloadMe.json.data.user.phone, expectedNormalizedPhone);
});
