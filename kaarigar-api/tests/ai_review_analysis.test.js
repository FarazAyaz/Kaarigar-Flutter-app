const test = require('node:test');
const assert = require('node:assert/strict');
const {
  classifySingleReviewRuleBased,
  aggregateAnalyzedReviews,
} = require('../src/services/ai/reviewAnalysis.service');

const BASE_URL = process.env.TEST_API_URL || 'http://localhost:5000';
const DEMO_PASS = process.env.SEED_DEMO_PASSWORD || 'Kaarigar!Demo#2026';
const ADMIN_EMAIL = process.env.ADMIN_EMAIL || 'admin@kaarigar.pk';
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

test('Review Analysis Unit: classifies English, Urdu, Roman Urdu, mixed text, and negations accurately', () => {
  const enPos = classifySingleReviewRuleBased({
    rating: 5,
    comment: 'Very punctual, polite, neat work and fair pricing.',
    tags: ['On time', 'Clean work'],
  });
  assert.equal(enPos.sentiment, 'positive');
  const enThemeKeys = enPos.detectedThemes.map((t) => t.key);
  assert.ok(enThemeKeys.includes('punctuality'));
  assert.ok(enThemeKeys.includes('professional_behavior'));
  assert.ok(enThemeKeys.includes('work_quality'));
  assert.ok(enThemeKeys.includes('pricing'));
  assert.ok(enThemeKeys.includes('cleanliness'));

  const romanNeg = classifySingleReviewRuleBased({
    rating: 2,
    comment: 'Waqt par nahi aaya, kaam bhi acha nahi tha aur paisay zyada liye.',
  });
  assert.equal(romanNeg.sentiment, 'negative');
  const romanThemeKeys = romanNeg.detectedThemes.map((t) => t.key);
  assert.ok(romanThemeKeys.includes('punctuality'));
  assert.ok(romanThemeKeys.includes('work_quality'));
  assert.ok(romanThemeKeys.includes('pricing'));

  const urduScriptPos = classifySingleReviewRuleBased({
    rating: 5,
    comment: 'بہترین کام، وقت کی پابندی اور شائستہ رویہ۔ میں مطمئن ہوں۔',
  });
  assert.equal(urduScriptPos.sentiment, 'positive');

  const mixedNeutral = classifySingleReviewRuleBased({
    rating: 3,
    comment: 'Kaam normal tha, guzara ho gaya.',
  });
  assert.equal(mixedNeutral.sentiment, 'neutral');

  const urduNeg = classifySingleReviewRuleBased({
    rating: 1,
    comment: 'کام اچھا نہیں تھا، دیر سے آیا اور رویہ خراب تھا۔',
  });
  assert.equal(urduNeg.sentiment, 'negative');
});

test('Review Analysis Unit: empty and insufficient data never fabricate trends or percentages', () => {
  const emptyAgg = aggregateAnalyzedReviews([], []);
  assert.equal(emptyAgg.totalReviews, 0);
  assert.equal(emptyAgg.averageRating, null);
  assert.equal(emptyAgg.hasSufficientData, false);
  assert.equal(emptyAgg.positiveSharePercent, null);
  assert.deepEqual(emptyAgg.sentimentDistribution, {
    positive: 0,
    neutral: 0,
    negative: 0,
  });
  assert.equal(emptyAgg.praisedQualities.length, 0);
  assert.equal(emptyAgg.commonComplaints.length, 0);

  const singleReview = [{ rating: 5, comment: 'Good electrician' }];
  const singleAgg = aggregateAnalyzedReviews(
    singleReview.map(classifySingleReviewRuleBased),
    singleReview
  );
  assert.equal(singleAgg.totalReviews, 1);
  assert.equal(singleAgg.hasSufficientData, false);
  assert.equal(singleAgg.positiveSharePercent, null);
  assert.ok(singleAgg.insufficientDataMessageEn.includes('At least 3'));
});

test('Review Analysis API: auth, role boundaries, ownership, invalid inputs, and privacy checks', async () => {
  // 1. Unauthenticated requests rejected with 401
  const noAuthWorker = await api('/ai/reviews/worker-summary');
  assert.equal(noAuthWorker.status, 401);

  const noAuthAdmin = await api('/ai/reviews/admin-insights');
  assert.equal(noAuthAdmin.status, 401);

  const noAuthBatch = await api('/ai/reviews/analyze', {
    method: 'POST',
    body: { reviews: [{ rating: 5, comment: 'Good work' }] },
  });
  assert.equal(noAuthBatch.status, 401);

  // 2. Role authorization checks (Customer cannot access worker summary or admin insights)
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const custOnWorker = await api('/ai/reviews/worker-summary', {
    token: customer.token,
  });
  assert.equal(custOnWorker.status, 403);

  const custOnAdmin = await api('/ai/reviews/admin-insights', {
    token: customer.token,
  });
  assert.equal(custOnAdmin.status, 403);

  // 3. Worker cannot access admin insights (403)
  const workerImran = await login('imran.electrician@demo.kaarigar.pk');
  const workerOnAdmin = await api('/ai/reviews/admin-insights', {
    token: workerImran.token,
  });
  assert.equal(workerOnAdmin.status, 403);

  // 4. Worker ownership: Imran sees only his own reviews, Kamran sees 0 reviews cleanly
  const imranSummaryRes = await api('/ai/reviews/worker-summary', {
    token: workerImran.token,
  });
  assert.equal(imranSummaryRes.status, 200);
  const imranSummary = imranSummaryRes.json.data;
  assert.equal(typeof imranSummary.totalReviews, 'number');
  assert.ok(imranSummary.sentimentDistribution);
  assert.ok(['ai', 'fallback'].includes(imranSummary.source));

  const workerKamran = await login('kamran.carpenter@demo.kaarigar.pk');
  const kamranSummaryRes = await api('/ai/reviews/worker-summary', {
    token: workerKamran.token,
  });
  assert.equal(kamranSummaryRes.status, 200);
  const kamranSummary = kamranSummaryRes.json.data;
  assert.equal(kamranSummary.totalReviews, 0);
  assert.equal(kamranSummary.hasSufficientData, false);
  assert.equal(kamranSummary.averageRating, null);
  assert.equal(kamranSummary.praisedQualities.length, 0);

  // 5. Admin insights return real aggregate counts, category insights, and zero customer PII
  const admin = await login(ADMIN_EMAIL, ADMIN_PASS);
  const adminInsightsRes = await api('/ai/reviews/admin-insights', {
    token: admin.token,
  });
  assert.equal(adminInsightsRes.status, 200);
  const adminInsights = adminInsightsRes.json.data;
  assert.ok(adminInsights.totalReviews >= 4);
  assert.ok(Array.isArray(adminInsights.categoryInsights));
  assert.equal(adminInsights.categoryInsights.length, 6);
  const serialized = JSON.stringify(adminInsights);
  assert.equal(serialized.includes('sara.ahmed@demo.kaarigar.pk'), false);
  assert.equal(serialized.includes('areeba.khan@demo.kaarigar.pk'), false);
  assert.equal(serialized.includes('+923'), false);

  // 6. Batch review analysis validation & multilingual classification
  const invalidBatch = await api('/ai/reviews/analyze', {
    method: 'POST',
    token: admin.token,
    body: { reviews: [] },
  });
  assert.equal(invalidBatch.status, 400);

  const overLimitBatch = await api('/ai/reviews/analyze', {
    method: 'POST',
    token: admin.token,
    body: {
      reviews: Array.from({ length: 31 }, (_, i) => ({
        rating: 5,
        comment: `Review ${i}`,
      })),
    },
  });
  assert.equal(overLimitBatch.status, 400);

  const validBatch = await api('/ai/reviews/analyze', {
    method: 'POST',
    token: admin.token,
    body: {
      reviews: [
        { rating: 5, comment: 'Very punctual, clean work and fair price' },
        { rating: 2, comment: 'Late aaya aur mehanga charge kiya' },
        { rating: 3, comment: 'Kaam normal tha' },
      ],
    },
  });
  assert.equal(validBatch.status, 200);
  assert.equal(validBatch.json.data.totalReviews, 3);
  assert.equal(validBatch.json.data.hasSufficientData, true);
  assert.deepEqual(validBatch.json.data.sentimentDistribution, {
    positive: 1,
    neutral: 1,
    negative: 1,
  });
});
