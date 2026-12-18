const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

// Minimal env defaults so unit tests can load modules without requiring live secrets
process.env.NODE_ENV = 'test';
process.env.DATABASE_URL =
  process.env.DATABASE_URL || 'postgresql://postgres:postgres@localhost:5432/kaarigar_test';
process.env.JWT_SECRET =
  process.env.JWT_SECRET || 'test-jwt-secret-for-vision-unit-tests-12345';

const geminiProvider = require('../src/services/ai/geminiProvider');
const {
  analyzeDiagnosisImages,
} = require('../src/services/ai/visionDiagnosis.service');
const { buildRuleBasedDiagnosis } = require('../src/services/ai/diagnosisEngine');

// Minimal valid 1x1 PNG bytes (magic bytes 89 50 4E 47 0D 0A 1A 0A ...)
const VALID_PNG_BYTES = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  'base64'
);

function createTempFile(filename, bytes) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'kaarigar-vision-'));
  const filePath = path.join(dir, filename);
  fs.writeFileSync(filePath, bytes);
  return {
    dir,
    file: {
      path: filePath,
      filename,
      mimetype: filename.endsWith('.png') ? 'image/png' : 'image/jpeg',
    },
    cleanup() {
      try {
        fs.rmSync(dir, { recursive: true, force: true });
      } catch (_) {}
    },
  };
}

function makeMockGemini(mockResponseOrError, { configured = true } = {}) {
  const calls = [];
  return {
    calls,
    isConfigured: () => configured,
    fileToInlinePart: geminiProvider.fileToInlinePart,
    async generateJson(args) {
      calls.push(args);
      if (mockResponseOrError instanceof Error) {
        throw mockResponseOrError;
      }
      return mockResponseOrError;
    },
  };
}

test('Gemini Vision: relevant home-service image (leaking water pipe) returns structured diagnosis', async () => {
  const tmp = createTempFile('pipe-leak.png', VALID_PNG_BYTES);
  try {
    const mockGemini = makeMockGemini({
      imageStatus: 'relevant',
      detectedObject: 'Under-sink PVC water pipe',
      visibleIssue: 'Water droplets and dampness visible around the threaded elbow joint',
      confidenceLevel: 'high',
      confidence: 0.88,
      suggestedServiceCategory: 'plumber',
      clarificationNeeded: null,
      clarificationNeededUr: null,
      issueTitleEn: 'Possible Under-Sink Pipe Joint Leak',
      issueTitleUr: 'سنک کے نیچے پائپ جوائنٹ سے ممکنہ لیکج',
      summaryEn:
        'Visible moisture around the under-sink PVC pipe joint suggests a loose fitting or worn washer.',
      summaryUr: 'سنک کے نیچے پائپ کے جوڑ پر پانی نظر آ رہا ہے جو ڈھیلے جوائنٹ یا واشر کی وجہ سے ہو سکتا ہے۔',
      possibleCausesEn: ['Loose threaded pipe nut', 'Worn rubber gasket or washer'],
      possibleCausesUr: ['پائپ کا نٹ ڈھیلا ہونا', 'ربڑ واشر کا گھس جانا'],
      safeBasicChecksEn: ['Place a bucket underneath and shut off the under-sink angle valve.'],
      safeBasicChecksUr: ['نیچے بالٹی رکھیں اور سنک کا والو بند کریں۔'],
      professionalTasksEn: ['Re-sealing or replacing the leaking PVC elbow and washer'],
      professionalTasksUr: ['پائپ جوائنٹ اور واشر کی تبدیلی'],
      urgencySuggestion: 'today',
    });

    const res = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      cleanText: '',
      locale: 'en',
      geminiClient: mockGemini,
    });

    assert.equal(mockGemini.calls.length, 1);
    assert.equal(mockGemini.calls[0].userParts.length, 2, 'Should include prompt text + inline image');
    assert.equal(mockGemini.calls[0].userParts[1].inlineData.mimeType, 'image/png');
    assert.equal(res.visionStatus, 'relevant');
    assert.equal(res.imageAnalyzed, true);
    assert.equal(res.source, 'gemini_vision');
    assert.equal(res.detectedObject, 'Under-sink PVC water pipe');
    assert.match(res.visibleIssue, /Water droplets/i);
    assert.equal(res.confidenceLevel, 'high');
    assert.equal(res.confidence, 0.88);
    assert.equal(res.suggestedServiceCategory, 'plumber');
    assert.equal(res.category, 'plumber');
    assert.equal(res.clarificationNeeded, null);
    assert.ok(res.possibleCausesEn.length >= 2);
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Vision: relevant electrical hazard photo triggers deterministic safety override', async () => {
  const tmp = createTempFile('burnt-board.png', VALID_PNG_BYTES);
  try {
    const mockGemini = makeMockGemini({
      imageStatus: 'relevant',
      detectedObject: 'Wall electrical switchboard',
      visibleIssue: 'Black burn marks and melted plastic around the socket with exposed wire',
      confidenceLevel: 'high',
      confidence: 0.91,
      suggestedServiceCategory: 'electrician',
      clarificationNeeded: null,
      clarificationNeededUr: null,
      issueTitleEn: 'Scorched Electrical Socket',
      issueTitleUr: 'جلا ہوا بجلی کا ساکٹ',
      summaryEn: 'Visible burn marks around the wall socket.',
      summaryUr: 'ساکٹ کے گرد جلنے کے نشانات ہیں۔',
      possibleCausesEn: ['Overloaded socket or loose internal wire connection'],
      possibleCausesUr: ['اوورلوڈ یا ڈھیلی تار'],
      safeBasicChecksEn: [
        'Stay away from the outlet.',
        'Open the electrical panel and tighten the breaker.',
      ],
      safeBasicChecksUr: ['ساکٹ سے دور رہیں۔'],
      professionalTasksEn: ['Replacing burnt socket and testing circuit safely'],
      professionalTasksUr: ['جلا ہوا ساکٹ تبدیل کرنا'],
      urgencySuggestion: 'now',
    });

    const res = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      cleanText: 'Burning smell from socket',
      locale: 'en',
      geminiClient: mockGemini,
    });

    assert.equal(res.suggestedServiceCategory, 'electrician');
    assert.equal(res.safetyAlert.isDangerous, true);
    assert.equal(res.safetyAlert.hazardType, 'electrical_fire_shock');
    // Emergency safety override clears DIY checks completely
    assert.equal(res.safeBasicChecksEn.length, 0);
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Vision: unrelated image (laptop) identifies actual object and does NOT invent home-service fault', async () => {
  const tmp = createTempFile('laptop.png', VALID_PNG_BYTES);
  try {
    const mockGemini = makeMockGemini({
      imageStatus: 'unrelated',
      detectedObject: 'Laptop computer on a desk',
      visibleIssue: null,
      confidenceLevel: 'high',
      confidence: 0.92,
      suggestedServiceCategory: null,
      clarificationNeeded:
        'This image shows a laptop, which is not covered by Kaarigar home-service categories. Please upload a clear photo of an AC, electrical, plumbing, carpentry, mechanic, or paint issue.',
      clarificationNeededUr:
        'اس تصویر میں لیپ ٹاپ نظر آ رہا ہے جو کاریگر کی ہوم سروسز میں شامل نہیں۔ براہ کرم متعلقہ گھریلو مسئلے کی تصویر اپ لوڈ کریں۔',
      issueTitleEn: 'Unrelated Image: Laptop Detected',
      issueTitleUr: 'غیر متعلقہ تصویر: لیپ ٹاپ',
      summaryEn: 'A laptop is visible with no home-service equipment shown.',
      summaryUr: 'تصویر میں لیپ ٹاپ نظر آ رہا ہے۔',
      possibleCausesEn: [],
      possibleCausesUr: [],
      safeBasicChecksEn: [],
      safeBasicChecksUr: [],
      professionalTasksEn: [],
      professionalTasksUr: [],
      urgencySuggestion: 'scheduled',
    });

    const res = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      cleanText: '',
      locale: 'en',
      geminiClient: mockGemini,
    });

    assert.equal(res.visionStatus, 'unrelated');
    assert.equal(res.imageAnalyzed, true);
    assert.equal(res.isRelevant, false);
    assert.equal(res.detectedObject, 'Laptop computer on a desk');
    assert.equal(res.visibleIssue, null);
    assert.equal(res.suggestedServiceCategory, null);
    assert.equal(res.category, null);
    assert.equal(res.possibleCausesEn.length, 0);
    assert.ok(res.clarificationNeeded && res.clarificationNeeded.toLowerCase().includes('laptop'));
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Vision: blurry or unclear image asks user for a clearer photo without inventing damage', async () => {
  const tmp = createTempFile('blurry.png', VALID_PNG_BYTES);
  try {
    const mockGemini = makeMockGemini({
      imageStatus: 'unclear',
      detectedObject: null,
      visibleIssue: null,
      confidenceLevel: 'low',
      confidence: 0.2,
      suggestedServiceCategory: null,
      clarificationNeeded:
        'The uploaded photo is too blurry to identify the object or any damage. Please upload a clearer, well-lit close-up photo.',
      clarificationNeededUr:
        'تصویر بہت دھندلی ہے۔ براہ کرم روشنی میں صاف اور قریب سے تصویر اپ لوڈ کریں۔',
      issueTitleEn: null,
      issueTitleUr: null,
      summaryEn: null,
      summaryUr: null,
      possibleCausesEn: [],
      possibleCausesUr: [],
      safeBasicChecksEn: [],
      safeBasicChecksUr: [],
      professionalTasksEn: [],
      professionalTasksUr: [],
      urgencySuggestion: 'scheduled',
    });

    const res = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      locale: 'en',
      geminiClient: mockGemini,
    });

    assert.equal(res.visionStatus, 'unclear');
    assert.equal(res.detectedObject, null);
    assert.equal(res.visibleIssue, null);
    assert.equal(res.suggestedServiceCategory, null);
    assert.equal(res.confidenceLevel, 'low');
    assert.match(res.clarificationNeeded, /clearer/i);
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Vision: rejects invalid/corrupted image disguised as JPG with HTTP 400', async () => {
  const tmp = createTempFile('fake.jpg', Buffer.from('this is plain text not an image'));
  try {
    await assert.rejects(
      () =>
        analyzeDiagnosisImages({
          photoFiles: [tmp.file],
          geminiClient: makeMockGemini({}),
        }),
      (err) => err.statusCode === 400 && /valid JPG, PNG, or WebP/i.test(err.message)
    );
    assert.equal(fs.existsSync(tmp.file.path), false, 'Invalid uploaded file should be removed');
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Vision: missing GEMINI_API_KEY handles photo-only and photo+text honestly without inventing damage', async () => {
  const tmp = createTempFile('ac.png', VALID_PNG_BYTES);
  try {
    const mockMissing = makeMockGemini({}, { configured: false });

    // Photo-only: must NOT invent electrician or damage
    const photoOnly = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      cleanText: '',
      locale: 'en',
      geminiClient: mockMissing,
    });
    assert.equal(photoOnly.visionStatus, 'api_key_missing');
    assert.equal(photoOnly.imageAnalyzed, false);
    assert.equal(photoOnly.detectedObject, null);
    assert.equal(photoOnly.visibleIssue, null);
    assert.equal(photoOnly.suggestedServiceCategory, null);
    assert.match(photoOnly.clarificationNeeded, /GEMINI_API_KEY/i);

    // Photo + text: preserves honest text fallback while clearly noting photo was not analyzed
    const textFallback = buildRuleBasedDiagnosis({ text: 'AC not cooling', locale: 'en' });
    const withText = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      cleanText: 'AC not cooling',
      locale: 'en',
      fallbackBaseline: textFallback,
      geminiClient: mockMissing,
    });
    assert.equal(withText.visionStatus, 'api_key_missing');
    assert.equal(withText.imageAnalyzed, false);
    assert.equal(withText.suggestedServiceCategory, 'ac');
    assert.equal(withText.usedFallback, true);
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Vision: handles HTTP 429 rate limits and API failures gracefully', async () => {
  const tmp = createTempFile('ac.png', VALID_PNG_BYTES);
  try {
    const rateErr = new Error('Gemini API rate limit or quota exceeded (HTTP 429)');
    rateErr.code = 'GEMINI_RATE_LIMIT';
    const rateRes = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      geminiClient: makeMockGemini(rateErr),
    });
    assert.equal(rateRes.visionStatus, 'rate_limited');
    assert.equal(rateRes.imageAnalyzed, false);
    assert.equal(rateRes.suggestedServiceCategory, null);
    assert.match(rateRes.clarificationNeeded, /rate limit/i);

    const apiErr = new Error('Gemini API HTTP 503');
    apiErr.code = 'GEMINI_API_ERROR';
    const errRes = await analyzeDiagnosisImages({
      photoFiles: [tmp.file],
      geminiClient: makeMockGemini(apiErr),
    });
    assert.equal(errRes.visionStatus, 'error');
    assert.equal(errRes.imageAnalyzed, false);
    assert.equal(errRes.suggestedServiceCategory, null);
  } finally {
    tmp.cleanup();
  }
});

test('Gemini Provider: sends GEMINI_API_KEY strictly via x-goog-api-key header, never in URL', async () => {
  const prevKey = process.env.GEMINI_API_KEY;
  const origFetch = global.fetch;
  let capturedUrl = '';
  let capturedHeaders = {};
  const fakeSecret = 'AIzaSyTestOnlyMockKeyNeverLogged12345';

  try {
    process.env.GEMINI_API_KEY = fakeSecret;
    global.fetch = async (url, options) => {
      capturedUrl = String(url);
      capturedHeaders = options?.headers || {};
      return {
        ok: true,
        status: 200,
        async json() {
          return {
            candidates: [
              { content: { parts: [{ text: '{"ok":true}' }] } },
            ],
          };
        },
      };
    };

    const result = await geminiProvider.generateJson({
      systemPrompt: 'Return JSON',
      userParts: [{ text: 'ping' }],
    });

    assert.deepEqual(result, { ok: true });
    assert.equal(capturedUrl.includes(fakeSecret), false, 'API key must NOT appear in request URL');
    assert.equal(capturedHeaders['x-goog-api-key'], fakeSecret);
  } finally {
    global.fetch = origFetch;
    if (prevKey === undefined) {
      delete process.env.GEMINI_API_KEY;
    } else {
      process.env.GEMINI_API_KEY = prevKey;
    }
  }
});

test('Gemini Env Config: reads process.env dynamically, strips accidental quotes, and rejects placeholders', () => {
  const env = require('../src/utils/env');
  const prevKey = process.env.GEMINI_API_KEY;
  const prevModel = process.env.GEMINI_MODEL;

  try {
    // Missing key
    delete process.env.GEMINI_API_KEY;
    delete process.env.GEMINI_MODEL;
    assert.equal(geminiProvider.isConfigured(), false);
    assert.equal(env.geminiModel, 'gemini-3.5-flash-lite');

    // Placeholder key
    process.env.GEMINI_API_KEY = 'your_gemini_api_key_here';
    assert.equal(geminiProvider.isConfigured(), false);

    // Quoted real-looking key & model (common when pasted into Railway Variables)
    process.env.GEMINI_API_KEY = ' "AIzaSyQuotedTestKey1234567890" ';
    process.env.GEMINI_MODEL = ' "gemini-2.5-flash" ';
    assert.equal(geminiProvider.isConfigured(), true);
    assert.equal(env.geminiApiKey, 'AIzaSyQuotedTestKey1234567890');
    assert.equal(env.geminiModel, 'gemini-2.5-flash');
  } finally {
    if (prevKey === undefined) delete process.env.GEMINI_API_KEY;
    else process.env.GEMINI_API_KEY = prevKey;
    if (prevModel === undefined) delete process.env.GEMINI_MODEL;
    else process.env.GEMINI_MODEL = prevModel;
  }
});

test('aiService.diagnoseProblem: when GEMINI_API_KEY IS set and Gemini fails with 503, never falsely claims key is missing', async () => {
  const aiService = require('../src/services/ai/aiService');
  const prevKey = process.env.GEMINI_API_KEY;
  const origFetch = global.fetch;

  try {
    process.env.GEMINI_API_KEY = 'AIzaSyMockConfiguredKeyForErrorTest12345';
    global.fetch = async () => ({
      ok: false,
      status: 503,
      async json() {
        return {};
      },
    });

    const res = await aiService.diagnoseProblem({
      text: 'AC not cooling properly',
      locale: 'en',
    });

    assert.equal(res.usedFallback, true);
    assert.equal(res.category, 'ac');
    assert.ok(res.fallbackNoticeEn);
    assert.equal(
      /no live AI API key configured/i.test(res.fallbackNoticeEn),
      false,
      'Must NOT falsely claim GEMINI_API_KEY is missing when key IS configured'
    );
  } finally {
    global.fetch = origFetch;
    if (prevKey === undefined) delete process.env.GEMINI_API_KEY;
    else process.env.GEMINI_API_KEY = prevKey;
  }
});
