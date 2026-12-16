const test = require('node:test');
const assert = require('node:assert/strict');
const { computePriceEstimate } = require('../src/services/ai/priceEstimator.service');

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

test('Fair Price Unit: estimates all 6 categories, complexity levels, area variance, and labor/material rules', () => {
  const sampleStats = {
    workerRateCount: 3,
    verifiedWorkerCount: 3,
    areaWorkerCount: 2,
    cityWorkerCount: 3,
    workerRateMedian: 1400,
    areaWorkerRateMedian: 1500,
    cityWorkerRateMedian: 1400,
    workerRateMin: 1200,
    workerRateMax: 1600,
    completedBookingCount: 4,
    areaBookingCount: 2,
    completedBookingMedian: 2200,
    areaBookingMedian: 2400,
  };

  const categories = [
    ['electrician', 'Ceiling fan capacitor replacement and breaker check'],
    ['plumber', 'Kitchen sink pipe leaking and tap washer replacement'],
    ['ac', 'Split AC not cooling, needs gas check and coil cleaning'],
    ['carpenter', 'Bedroom wooden door lock jammed and hinge loose'],
    ['mechanic', 'Car brake pad noise and weak battery inspection'],
    ['painter', 'Bedroom wall seepage treatment and emulsion paint'],
  ];

  for (const [category, problemDescription] of categories) {
    const est = computePriceEstimate({
      category,
      problemDescription,
      city: 'Islamabad',
      area: 'G-10',
      complexity: 'standard',
      dbStats: sampleStats,
    });
    assert.equal(est.canEstimate, true, `${category} should estimate`);
    assert.equal(est.currency, 'PKR');
    assert.ok(est.minPrice > 0 && est.maxPrice > est.minPrice);
    assert.ok(est.laborCost && est.laborCost.min > 0 && est.laborCost.max > est.laborCost.min);
    assert.ok(est.materialCost && est.materialCost.min > 0, `${category} should include material range for parts task`);
    assert.ok(est.assumptionsEn.length >= 2);
    assert.ok(est.priceFactorsEn.length >= 2);
    assert.ok(est.disclaimerEn.toLowerCase().includes('not a confirmed worker quotation'));
    assert.equal(est.confidenceLevel, 'high');
  }

  // Complexity scaling: simple < standard < complex
  const simple = computePriceEstimate({
    category: 'electrician',
    problemDescription: 'Single room switch inspection and loose wire check',
    city: 'Islamabad',
    area: 'G-10',
    complexity: 'simple',
    materialsProvidedByCustomer: true,
    dbStats: sampleStats,
  });
  const complex = computePriceEstimate({
    category: 'electrician',
    problemDescription: 'Full distribution board rewiring and breaker replacement',
    city: 'Islamabad',
    area: 'G-10',
    complexity: 'complex',
    materialsProvidedByCustomer: true,
    dbStats: sampleStats,
  });
  assert.equal(simple.materialCost, null, 'Material cost must be omitted when customer supplies parts');
  assert.equal(complex.materialCost, null);
  assert.ok(complex.minPrice > simple.minPrice && complex.maxPrice > simple.maxPrice);

  // Outer area travel variance: Bahria Town > G-10
  const central = computePriceEstimate({
    category: 'plumber',
    problemDescription: 'Under-sink water pipe leaking in kitchen',
    city: 'Islamabad',
    area: 'G-10',
    complexity: 'standard',
    materialsProvidedByCustomer: true,
    dbStats: { ...sampleStats, areaWorkerCount: 0, areaWorkerRateMedian: null },
  });
  const outer = computePriceEstimate({
    category: 'plumber',
    problemDescription: 'Under-sink water pipe leaking in kitchen',
    city: 'Rawalpindi',
    area: 'Bahria Town',
    complexity: 'standard',
    materialsProvidedByCustomer: true,
    dbStats: { ...sampleStats, areaWorkerCount: 0, areaWorkerRateMedian: null },
  });
  assert.ok(outer.maxPrice > central.maxPrice, 'Outer zone should reflect modest travel factor');
});

test('Fair Price Unit: handles insufficient job details and zero historical DB data honestly', () => {
  // 1. Vague / insufficient job info -> refuses to fabricate a PKR range
  const vague = computePriceEstimate({
    category: 'ac',
    problemDescription: 'help',
    locale: 'en',
  });
  assert.equal(vague.canEstimate, false);
  assert.equal(vague.minPrice, null);
  assert.equal(vague.maxPrice, null);
  assert.equal(vague.needsFollowUp, true);
  assert.ok(vague.followUpQuestions.length >= 1);

  // 2. Zero DB pricing history -> uses clearly labelled configurable baseline with low confidence
  const noDb = computePriceEstimate({
    category: 'painter',
    problemDescription: 'Repaint bedroom wall with damp patch putty and emulsion',
    city: 'Lahore',
    area: 'Model Town',
    complexity: 'standard',
    dbStats: {
      workerRateCount: 0,
      verifiedWorkerCount: 0,
      areaWorkerCount: 0,
      cityWorkerCount: 0,
      workerRateMedian: null,
      areaWorkerRateMedian: null,
      cityWorkerRateMedian: null,
      workerRateMin: null,
      workerRateMax: null,
      completedBookingCount: 0,
      areaBookingCount: 0,
      completedBookingMedian: null,
      areaBookingMedian: null,
    },
  });
  assert.equal(noDb.canEstimate, true);
  assert.equal(noDb.confidenceLevel, 'low');
  assert.equal(noDb.dataSummary.usesConfigurableBaseline, true);
  assert.ok(noDb.reliabilityNoticeEn.toLowerCase().includes('not a verified market rate'));
});

test('Fair Price API: auth/RBAC, validation, real DB pricing data, follow-ups, and diagnosis-to-search integration', async () => {
  // 1. Unauthenticated -> 401
  const noAuth = await api('/ai/estimate-price', {
    method: 'POST',
    body: { category: 'ac', problemDescription: 'AC not cooling' },
  });
  assert.equal(noAuth.status, 401);

  // 2. Worker role -> 403
  const worker = await login('imran.electrician@demo.kaarigar.pk');
  const workerRes = await api('/ai/estimate-price', {
    method: 'POST',
    token: worker.token,
    body: { category: 'ac', problemDescription: 'AC not cooling' },
  });
  assert.equal(workerRes.status, 403);

  // 3. Customer: invalid category -> 400
  const customer = await login('sara.ahmed@demo.kaarigar.pk');
  const badCat = await api('/ai/estimate-price', {
    method: 'POST',
    token: customer.token,
    body: { category: 'spaceship', problemDescription: 'Fix thruster' },
  });
  assert.equal(badCat.status, 400);

  // 4. Diagnosis -> Fair Price Estimate using REAL DB worker rates & completed AC bookings
  const diagRes = await api('/ai/diagnose', {
    method: 'POST',
    token: customer.token,
    body: {
      text: 'Split AC chal raha hai lekin cooling nahi ho rahi shayad gas kam hai',
      locale: 'en',
    },
  });
  assert.equal(diagRes.status, 200);
  const diag = diagRes.json.data;

  // Missing area & complexity -> returns estimate + follow-up questions
  const est1 = await api('/ai/estimate-price', {
    method: 'POST',
    token: customer.token,
    body: {
      category: diag.category,
      problemDescription: 'Split AC not cooling, possible low gas',
      diagnosisTitle: diag.issueTitleEn,
      diagnosisSummary: diag.summaryEn,
      locale: 'en',
    },
  });
  assert.equal(est1.status, 200, JSON.stringify(est1.json));
  assert.equal(est1.json.data.canEstimate, true);
  assert.equal(est1.json.data.currency, 'PKR');
  assert.equal(est1.json.data.needsFollowUp, true);
  assert.ok(est1.json.data.dataSummary.workerRateCount >= 1, 'Expected real DB AC worker rates');
  assert.ok(est1.json.data.dataSummary.completedBookingCount >= 1, 'Expected real DB completed AC bookings');
  assert.equal(est1.json.data.dataSummary.usesConfigurableBaseline, false);
  assert.ok(est1.json.data.laborCost && est1.json.data.materialCost);

  // Follow-up refinement with city, area, complexity -> high reliability, no remaining follow-ups
  const est2 = await api('/ai/estimate-price', {
    method: 'POST',
    token: customer.token,
    body: {
      category: diag.category,
      problemDescription: 'Split AC not cooling, possible low gas',
      diagnosisTitle: diag.issueTitleEn,
      city: 'Islamabad',
      area: 'G-10',
      complexity: 'standard',
      materialsProvidedByCustomer: false,
      locale: 'ur',
    },
  });
  assert.equal(est2.status, 200);
  assert.equal(est2.json.data.needsFollowUp, false);
  assert.equal(est2.json.data.confidenceLevel, 'high');
  assert.ok(est2.json.data.reliabilityNoticeUr.length > 10);

  // 5. Admin role also allowed (200)
  const admin = await login('admin@kaarigar.pk', ADMIN_PASS);
  const adminRes = await api('/ai/estimate-price', {
    method: 'POST',
    token: admin.token,
    body: {
      category: 'carpenter',
      problemDescription: 'Kitchen cabinet hinge loose and wooden door sticking',
      city: 'Rawalpindi',
      area: 'Saddar',
      complexity: 'simple',
    },
  });
  assert.equal(adminRes.status, 200);
  assert.equal(adminRes.json.data.category, 'carpenter');
  assert.ok(adminRes.json.data.minPrice < adminRes.json.data.maxPrice);
});
