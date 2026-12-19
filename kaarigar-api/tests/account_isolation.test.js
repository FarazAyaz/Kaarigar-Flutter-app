const test = require('node:test');
const assert = require('node:assert/strict');

const BASE_URL =
  process.env.TEST_API_URL ||
  'https://kaarigar-flutter-app-production.up.railway.app';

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

function decodeJwtPayload(token) {
  return JSON.parse(
    Buffer.from(token.split('.')[1], 'base64url').toString('utf8')
  );
}

test('Account Isolation: Imran, Faraz, and Customer accounts resolve strictly to their own IDs, JWTs, and profiles', async () => {
  const suffix = Date.now().toString().slice(-6);
  const pass = 'IsoTestPass123';

  // 1. Register isolated test accounts (never modifying real user accounts)
  const imranEmail = `imran.iso.${suffix}@test.kaarigar.pk`;
  const farazEmail = `faraz.iso.${suffix}@test.kaarigar.pk`;
  const custEmail = `cust.iso.${suffix}@test.kaarigar.pk`;

  const regImran = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Imran Electrician Test',
      email: imranEmail,
      phone: `0301-1${suffix}`,
      password: pass,
      role: 'worker',
    },
  });
  assert.equal(regImran.status, 201, JSON.stringify(regImran.json));

  const regFaraz = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Faraz Ijaz Test',
      email: farazEmail,
      phone: `0302-2${suffix}`,
      password: pass,
      role: 'worker',
    },
  });
  assert.equal(regFaraz.status, 201, JSON.stringify(regFaraz.json));

  const regCust = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Sara Customer Test',
      email: custEmail,
      phone: `0303-3${suffix}`,
      password: pass,
      role: 'customer',
    },
  });
  assert.equal(regCust.status, 201, JSON.stringify(regCust.json));

  // 2. Save distinct worker profiles for Imran and Faraz
  const saveImran = await api('/workers/me/profile', {
    method: 'PUT',
    token: regImran.json.data.token,
    body: {
      fullName: 'Imran Electrician Test',
      category: 'electrician',
      skills: ['UPS Installation', 'House Wiring'],
      rate: 1000,
      city: 'Islamabad',
      area: 'G-10',
      workingHours: '9:00 AM - 6:00 PM',
      experienceYears: 10,
      bio: 'Imran electrician profile.',
    },
  });
  assert.equal(saveImran.status, 200, JSON.stringify(saveImran.json));

  const saveFaraz = await api('/workers/me/profile', {
    method: 'PUT',
    token: regFaraz.json.data.token,
    body: {
      fullName: 'Faraz Ijaz Test',
      category: 'plumber',
      skills: ['Pipe Leak Repair'],
      rate: 900,
      city: 'Peshawar',
      area: 'Hayatabad',
      workingHours: '10:00 AM - 7:00 PM',
      experienceYears: 5,
      bio: 'Faraz plumber profile.',
    },
  });
  assert.equal(saveFaraz.status, 200, JSON.stringify(saveFaraz.json));

  // 3. Login as Imran -> verify JWT claims, /auth/me, and /workers/me/profile belong strictly to Imran
  const loginImran = await api('/auth/login', {
    method: 'POST',
    body: { email: imranEmail, password: pass },
  });
  assert.equal(loginImran.status, 200);
  const imranToken = loginImran.json.data.token;
  const imranClaims = decodeJwtPayload(imranToken);
  assert.equal(imranClaims.sub, loginImran.json.data.user.id);
  assert.equal(imranClaims.email, imranEmail);
  assert.equal(imranClaims.role, 'worker');

  const imranMe = await api('/auth/me', { token: imranToken });
  assert.equal(imranMe.status, 200);
  assert.equal(imranMe.json.data.user.id, imranClaims.sub);
  assert.equal(imranMe.json.data.user.name, 'Imran Electrician Test');

  const imranProf = await api('/workers/me/profile', { token: imranToken });
  assert.equal(imranProf.status, 200);
  assert.equal(imranProf.json.data.profile.userId, imranClaims.sub);
  assert.equal(imranProf.json.data.profile.area, 'G-10');
  assert.equal(imranProf.json.data.profile.category, 'electrician');

  // 4. Logout -> Login as Faraz -> verify JWT claims, /auth/me, and /workers/me/profile belong strictly to Faraz
  await api('/auth/logout', { method: 'POST', token: imranToken });

  const loginFaraz = await api('/auth/login', {
    method: 'POST',
    body: { email: farazEmail, password: pass },
  });
  assert.equal(loginFaraz.status, 200);
  const farazToken = loginFaraz.json.data.token;
  const farazClaims = decodeJwtPayload(farazToken);
  assert.notEqual(farazClaims.sub, imranClaims.sub);
  assert.equal(farazClaims.sub, loginFaraz.json.data.user.id);
  assert.equal(farazClaims.email, farazEmail);

  const farazMe = await api('/auth/me', { token: farazToken });
  assert.equal(farazMe.status, 200);
  assert.equal(farazMe.json.data.user.id, farazClaims.sub);
  assert.equal(farazMe.json.data.user.name, 'Faraz Ijaz Test');

  const farazProf = await api('/workers/me/profile', { token: farazToken });
  assert.equal(farazProf.status, 200);
  assert.equal(farazProf.json.data.profile.userId, farazClaims.sub);
  assert.equal(farazProf.json.data.profile.area, 'Hayatabad');
  assert.equal(farazProf.json.data.profile.category, 'plumber');

  // 5. Logout -> Login as Imran again -> still Imran (never Faraz)
  await api('/auth/logout', { method: 'POST', token: farazToken });
  const loginImranAgain = await api('/auth/login', {
    method: 'POST',
    body: { email: imranEmail, password: pass },
  });
  assert.equal(loginImranAgain.status, 200);
  assert.equal(loginImranAgain.json.data.user.id, imranClaims.sub);
  assert.equal(loginImranAgain.json.data.user.name, 'Imran Electrician Test');

  // 6. Cross-role isolation: Customer cannot access worker/admin routes; Worker cannot access admin routes
  const custLogin = await api('/auth/login', {
    method: 'POST',
    body: { email: custEmail, password: pass },
  });
  assert.equal(custLogin.status, 200);
  const custToken = custLogin.json.data.token;
  assert.equal((await api('/workers/me/profile', { token: custToken })).status, 403);
  assert.equal((await api('/admin/stats', { token: custToken })).status, 403);
  assert.equal((await api('/admin/stats', { token: imranToken })).status, 403);
});
