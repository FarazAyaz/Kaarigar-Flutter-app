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

async function login(email) {
  const { status, json } = await api('/auth/login', {
    method: 'POST',
    body: { email, password: DEMO_PASS },
  });
  assert.equal(status, 200, `Login failed for ${email}: ${JSON.stringify(json)}`);
  return json.data;
}

test('Phase 3: Text messages, Urdu auto-translation, polling ?after=, mark read, voice upload, and 403 participant guard', async () => {
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const worker = await login('imran.electrician@demo.kaarigar.pk');
  const outsider = await login('hamza.siddiqui@demo.kaarigar.pk');

  // Ensure Imran is available
  await api('/workers/me/availability', {
    method: 'PATCH',
    token: worker.token,
    body: { isAvailable: true },
  });

  const workersRes = await api('/workers?category=electrician&availableNow=true');
  const imran = workersRes.json.data.workers.find((w) => w.userId === worker.user.id);
  assert.ok(imran, 'Imran should be available');

  const bookingRes = await api('/bookings', {
    method: 'POST',
    token: customer.token,
    body: {
      workerId: imran.id,
      description: 'Ceiling fan capacitor making buzzing noise.',
      address: 'House 12, St 5, G-10/2',
      urgency: 'today',
      priceMin: 800,
      priceMax: 1200,
    },
  });
  assert.equal(bookingRes.status, 201, JSON.stringify(bookingRes.json));
  const bookingId = bookingRes.json.data.booking.id;

  // 1. Customer sends English message
  const msg1 = await api(`/bookings/${bookingId}/messages`, {
    method: 'POST',
    token: customer.token,
    body: { body: 'Can you come today?' },
  });
  assert.equal(msg1.status, 201, JSON.stringify(msg1.json));
  assert.equal(msg1.json.data.message.type, 'text');
  assert.ok(msg1.json.data.message.translatedBody, 'Expected Urdu translation');
  const afterTs = msg1.json.data.message.createdAt;

  // 2. Outsider cannot read or post messages (403)
  const outsiderRead = await api(`/bookings/${bookingId}/messages`, {
    token: outsider.token,
  });
  assert.equal(outsiderRead.status, 403);

  const outsiderPost = await api(`/bookings/${bookingId}/messages`, {
    method: 'POST',
    token: outsider.token,
    body: { body: 'Sneaky message' },
  });
  assert.equal(outsiderPost.status, 403);

  // 3. Worker sends Urdu quick reply
  const msg2 = await api(`/bookings/${bookingId}/messages`, {
    method: 'POST',
    token: worker.token,
    body: { body: 'جی میں آ رہا ہوں' },
  });
  assert.equal(msg2.status, 201, JSON.stringify(msg2.json));
  assert.equal(msg2.json.data.message.translatedBody, 'Yes, I am coming');

  // 4. Polling with ?after= returns only newer messages
  const polled = await api(
    `/bookings/${bookingId}/messages?after=${encodeURIComponent(afterTs)}`,
    { token: customer.token }
  );
  assert.equal(polled.status, 200);
  assert.ok(polled.json.data.messages.length >= 1);
  assert.ok(
    polled.json.data.messages.every((m) => m.id !== msg1.json.data.message.id),
    'Polling ?after= should exclude older message'
  );

  // 5. Mark read
  const readRes = await api(`/bookings/${bookingId}/messages/read`, {
    method: 'PATCH',
    token: customer.token,
  });
  assert.equal(readRes.status, 200);
  assert.ok(readRes.json.data.markedCount >= 1);

  // 6. Voice note upload via multipart/form-data (minimal valid WAV header)
  const wavBuf = Buffer.alloc(44);
  wavBuf.write('RIFF', 0);
  wavBuf.writeUInt32LE(36, 4);
  wavBuf.write('WAVEfmt ', 8);
  wavBuf.writeUInt32LE(16, 16);
  wavBuf.writeUInt16LE(1, 20);
  wavBuf.writeUInt16LE(1, 22);
  wavBuf.writeUInt32LE(8000, 24);
  wavBuf.writeUInt32LE(8000, 28);
  wavBuf.writeUInt16LE(1, 32);
  wavBuf.writeUInt16LE(8, 34);
  wavBuf.write('data', 36);
  wavBuf.writeUInt32LE(0, 40);

  const form = new FormData();
  form.append('mediaDurationSec', '4');
  form.append('audio', new Blob([wavBuf], { type: 'audio/wav' }), 'test-note.wav');

  const voiceRes = await fetch(`${BASE_URL}/bookings/${bookingId}/messages`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${worker.token}`,
      Accept: 'application/json',
    },
    body: form,
  });
  const voiceJson = await voiceRes.json();
  assert.equal(voiceRes.status, 201, JSON.stringify(voiceJson));
  assert.equal(voiceJson.data.message.type, 'voice');
  assert.match(voiceJson.data.message.audioUrl, /^\/uploads\/voice\//);

  // Reject invalid audio mime type
  const badForm = new FormData();
  badForm.append('audio', new Blob(['not audio'], { type: 'text/plain' }), 'evil.txt');
  const badVoice = await fetch(`${BASE_URL}/bookings/${bookingId}/messages`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${worker.token}` },
    body: badForm,
  });
  assert.equal(badVoice.status, 400);

  // 7. Threads endpoint
  const threadsRes = await api('/messages/threads', { token: customer.token });
  assert.equal(threadsRes.status, 200);
  assert.ok(Array.isArray(threadsRes.json.data.threads));

  // Cleanup: cancel test booking so Imran stays clean
  await api(`/bookings/${bookingId}/cancel`, {
    method: 'PATCH',
    token: customer.token,
    body: { reason: 'Test cleanup' },
  });
});
