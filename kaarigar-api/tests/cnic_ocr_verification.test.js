const test = require('node:test');
const assert = require('node:assert/strict');
const { parseCnicText, maskCnic } = require('../src/services/cnicOcr.service');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';
const ADMIN_PASS = process.env.SEED_ADMIN_PASSWORD || 'Kaarigar!Admin#2026';

// Valid minimal 1x1 PNG buffer (real PNG header/chunks accepted by Tesseract.js)
const TINY_PNG_BYTES = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  'base64'
);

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
  return { status: res.status, json, headers: res.headers };
}

async function login(email, password = DEMO_PASS) {
  const { status, json } = await api('/auth/login', {
    method: 'POST',
    body: { email, password },
  });
  assert.equal(status, 200, `Login failed for ${email}: ${JSON.stringify(json)}`);
  return json.data;
}

test('CNIC OCR Unit: parses all 6 Pakistani CNIC fields, returns null for unreadable text, and masks CNIC', () => {
  const sample = `
PAKISTAN
National Identity Card
ISLAMIC REPUBLIC OF PAKISTAN
Name
Muhammad Bilal Khan
Father Name
Abdul Rehman
Gender   Country of Stay
M        Pakistan
Identity Number
61101-4829103-7
Date of Birth
14.08.1993
Date of Issue
20.06.2020
Date of Expiry
20.06.2030
`;
  const parsed = parseCnicText(sample);
  assert.equal(parsed.fullName, 'Muhammad Bilal Khan');
  assert.equal(parsed.fatherOrHusbandName, 'Abdul Rehman');
  assert.equal(parsed.cnicNumber, '61101-4829103-7');
  assert.equal(parsed.dateOfBirth, '14/08/1993');
  assert.equal(parsed.issueDate, '20/06/2020');
  assert.equal(parsed.expiryDate, '20/06/2030');
  assert.equal(parsed.nadraVerified, false);
  assert.deepEqual(parsed.missingFields, []);

  // Unreadable / blank text must return null fields (never invent!)
  const empty = parseCnicText('   ');
  assert.equal(empty.fullName, null);
  assert.equal(empty.fatherOrHusbandName, null);
  assert.equal(empty.cnicNumber, null);
  assert.equal(empty.dateOfBirth, null);
  assert.equal(empty.issueDate, null);
  assert.equal(empty.expiryDate, null);
  assert.equal(empty.missingFields.length, 6);
  assert.equal(empty.nadraVerified, false);

  // Privacy masking
  assert.equal(maskCnic('61101-4829103-7'), '61101-*******-7');
});

test('CNIC OCR & Private Verification E2E: front/back upload, tesseract.js scan, validation, privacy, and admin review', async () => {
  // 1. Register a fresh worker and create their worker profile
  const suffix = Date.now().toString().slice(-6);
  const workerEmail = `cnic.worker.${suffix}@test.kaarigar.pk`;
  const reg = await api('/auth/register', {
    method: 'POST',
    body: {
      name: 'Bilal OCR Test',
      email: workerEmail,
      phone: `0301-8${suffix}`,
      password: 'WorkerPass123',
      role: 'worker',
    },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const workerToken = reg.json.data.token;

  const prof = await api('/workers/me/profile', {
    method: 'PUT',
    token: workerToken,
    body: {
      category: 'electrician',
      skills: ['House Wiring', 'UPS Installation'],
      rate: 1100,
      city: 'Islamabad',
      area: 'G-10',
      workingHours: '9:00 AM - 6:00 PM',
      bio: 'Experienced electrician testing CNIC verification.',
    },
  });
  assert.equal(prof.status, 200, JSON.stringify(prof.json));
  const workerProfileId = prof.json.data.profile.id;

  // 2. Real Node.js Tesseract.js OCR scan on uploaded front + back PNG images (no external API keys)
  const scanForm = new FormData();
  scanForm.append('frontImage', new Blob([TINY_PNG_BYTES], { type: 'image/png' }), 'front.png');
  scanForm.append('backImage', new Blob([TINY_PNG_BYTES], { type: 'image/png' }), 'back.png');
  const scanRes = await fetch(`${BASE_URL}/verification/scan-cnic`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${workerToken}` },
    body: scanForm,
  });
  const scanJson = await scanRes.json();
  assert.equal(scanRes.status, 200, JSON.stringify(scanJson));
  assert.equal(scanJson.data.ocrEngine, 'tesseract.js');
  assert.equal(scanJson.data.nadraVerified, false);
  // Blank 1x1 PNG has no text -> must NOT invent CNIC or name
  assert.equal(scanJson.data.cnicNumber, null);
  assert.equal(scanJson.data.fullName, null);

  // 3. Invalid image MIME type rejected with 400
  const badTypeForm = new FormData();
  badTypeForm.append('frontImage', new Blob(['not an image'], { type: 'text/plain' }), 'evil.txt');
  const badTypeRes = await fetch(`${BASE_URL}/verification/scan-cnic`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${workerToken}` },
    body: badTypeForm,
  });
  assert.equal(badTypeRes.status, 400);

  // 4. Oversized image (> 5 MB) rejected with 400
  const bigBuf = Buffer.alloc(5 * 1024 * 1024 + 512, 0);
  const bigForm = new FormData();
  bigForm.append('frontImage', new Blob([bigBuf], { type: 'image/png' }), 'huge.png');
  const bigRes = await fetch(`${BASE_URL}/verification/scan-cnic`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${workerToken}` },
    body: bigForm,
  });
  assert.equal(bigRes.status, 400);

  // 5. Submit verification with front + back images + structured extractedFields -> stays PENDING (never auto-approved!)
  const submitForm = new FormData();
  submitForm.append('identityDetails', 'CNIC: 61101-4829103-7 | Name: Muhammad Bilal Khan');
  submitForm.append('extractedText', 'Name\nMuhammad Bilal Khan\n61101-4829103-7');
  submitForm.append(
    'extractedFields',
    JSON.stringify({
      fullName: 'Muhammad Bilal Khan',
      fatherOrHusbandName: 'Abdul Rehman',
      cnicNumber: '61101-4829103-7',
      dateOfBirth: '14/08/1993',
      issueDate: '20/06/2020',
      expiryDate: '20/06/2030',
      ocrEngine: 'tesseract.js',
      confidence: 0.91,
    })
  );
  submitForm.append('skillDetails', '8 years experience in house wiring and UPS systems in G-10 Islamabad.');
  submitForm.append('document', new Blob([TINY_PNG_BYTES], { type: 'image/png' }), 'cnic_front.png');
  submitForm.append('backImage', new Blob([TINY_PNG_BYTES], { type: 'image/png' }), 'cnic_back.png');

  const submitRes = await fetch(`${BASE_URL}/verification`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${workerToken}` },
    body: submitForm,
  });
  const submitJson = await submitRes.json();
  assert.equal(submitRes.status, 201, JSON.stringify(submitJson));
  const created = submitJson.data.verification;
  assert.equal(created.status, 'pending');
  assert.ok(created.documentUrl.startsWith('/verification/documents/'));
  assert.ok(created.backDocumentUrl.startsWith('/verification/documents/'));
  assert.equal(created.extractedFields.fatherOrHusbandName, 'Abdul Rehman');
  assert.equal(created.extractedFields.dateOfBirth, '14/08/1993');

  // Verify worker is NOT auto-verified after OCR or submission
  const myStatus = await api('/verification/me', { token: workerToken });
  assert.equal(myStatus.status, 200);
  assert.equal(myStatus.json.data.isVerified, false);
  assert.equal(myStatus.json.data.status, 'pending');

  // 6. Privacy & Authorization checks on private CNIC documents and public worker endpoints
  const unauthDoc = await fetch(`${BASE_URL}${created.documentUrl}`);
  assert.equal(unauthDoc.status, 401);

  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const custScan = await fetch(`${BASE_URL}/verification/scan-cnic`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${customer.token}` },
    body: (() => {
      const f = new FormData();
      f.append('frontImage', new Blob([TINY_PNG_BYTES], { type: 'image/png' }), 'f.png');
      return f;
    })(),
  });
  assert.equal(custScan.status, 403);

  const custDoc = await fetch(`${BASE_URL}${created.documentUrl}`, {
    headers: { Authorization: `Bearer ${customer.token}` },
  });
  assert.equal(custDoc.status, 403);

  const otherWorker = await login('imran.electrician@demo.kaarigar.pk');
  const otherWorkerDoc = await fetch(`${BASE_URL}${created.documentUrl}`, {
    headers: { Authorization: `Bearer ${otherWorker.token}` },
  });
  assert.equal(otherWorkerDoc.status, 403);

  // Owning worker CAN view their own front & back CNIC documents (with private no-store header)
  const ownerFront = await fetch(`${BASE_URL}${created.documentUrl}`, {
    headers: { Authorization: `Bearer ${workerToken}` },
  });
  assert.equal(ownerFront.status, 200);
  assert.match(ownerFront.headers.get('cache-control') || '', /no-store/);

  // Public worker detail endpoint MUST NOT leak any CNIC number or private document URL
  const publicWorker = await api(`/workers/${workerProfileId}`);
  assert.equal(publicWorker.status, 200);
  const publicText = JSON.stringify(publicWorker.json);
  assert.ok(!publicText.includes('61101-4829103-7'), 'Public worker API leaked CNIC number!');
  assert.ok(!publicText.includes('/verification/documents/'), 'Public worker API leaked CNIC URL!');
  assert.ok(!publicText.includes('extractedFields'), 'Public worker API leaked extractedFields!');

  // 7. Admin reviews front + back documents & structured CNIC fields, then explicitly approves
  const admin = await login('admin@kaarigar.pk', ADMIN_PASS);
  const adminList = await api('/admin/verifications?status=pending', { token: admin.token });
  assert.equal(adminList.status, 200);
  const found = adminList.json.data.verifications.find((v) => v.id === created.id);
  assert.ok(found, 'Admin verification list should include the new request');
  assert.equal(found.backDocumentUrl, created.backDocumentUrl);
  assert.equal(found.extractedFields.cnicNumber, '61101-4829103-7');

  const adminFront = await fetch(`${BASE_URL}${created.documentUrl}`, {
    headers: { Authorization: `Bearer ${admin.token}` },
  });
  const adminBack = await fetch(`${BASE_URL}${created.backDocumentUrl}`, {
    headers: { Authorization: `Bearer ${admin.token}` },
  });
  assert.equal(adminFront.status, 200);
  assert.equal(adminBack.status, 200);

  const approveRes = await api(`/admin/verifications/${created.id}`, {
    method: 'PATCH',
    token: admin.token,
    body: {
      status: 'approved',
      adminRemark: 'Front & back CNIC images manually checked and verified.',
    },
  });
  assert.equal(approveRes.status, 200, JSON.stringify(approveRes.json));

  const afterApprove = await api('/verification/me', { token: workerToken });
  assert.equal(afterApprove.status, 200);
  assert.equal(afterApprove.json.data.isVerified, true);
});
