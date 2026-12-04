const CATEGORY_BASE_RANGES = {
  electrician: { min: 700, max: 1800, defaultTitle: 'Electrical wiring or appliance fault' },
  plumber: { min: 600, max: 1600, defaultTitle: 'Plumbing leak or fitting repair' },
  ac: { min: 1500, max: 4000, defaultTitle: 'AC cooling or service issue' },
  carpenter: { min: 800, max: 2200, defaultTitle: 'Door, lock, or woodwork repair' },
  mechanic: { min: 1000, max: 3000, defaultTitle: 'Vehicle mechanical or battery issue' },
  painter: { min: 2500, max: 7000, defaultTitle: 'Wall painting or touch-up job' },
};

const ISSUE_RULES = [
  {
    category: 'ac',
    pattern: /(ac|air\s*condition|inverter|split|thanda|cooling|gas|compressor|اے\s*سی|ٹھنڈا)/i,
    title: 'Low refrigerant gas or clogged AC filter',
    explanation:
      'Reduced cooling or indoor water dripping usually points to a dirty indoor coil/drain line or low refrigerant gas.',
    min: 2200,
    max: 4000,
    urgency: 'now',
  },
  {
    category: 'electrician',
    pattern: /(fan|pankha|capacitor|پنکھا)/i,
    title: 'Faulty ceiling fan capacitor or bearing',
    explanation:
      'Slow fan speed, humming noise, or intermittent stops typically require a capacitor replacement and wire check.',
    min: 800,
    max: 1200,
    urgency: 'today',
  },
  {
    category: 'electrician',
    pattern: /(ups|inverter|battery|breaker|db\s*box|short|spark|chingari|switch|socket|bijli|wiring|بجلی|سوئچ)/i,
    title: 'Electrical switchboard, breaker, or UPS fault',
    explanation:
      'Sparks, tripping breakers, or UPS faults should be inspected promptly to prevent wiring damage.',
    min: 900,
    max: 2200,
    urgency: 'now',
  },
  {
    category: 'plumber',
    pattern: /(tap|nalka|faucet|sink|leak|pipe|paani|pani|نل|پائپ|پانی|لیک)/i,
    title: 'Leaking tap, valve, or under-sink pipe',
    explanation:
      'A worn washer, loose union joint, or cracked PVC elbow is the most likely source of the water leak.',
    min: 600,
    max: 1300,
    urgency: 'now',
  },
  {
    category: 'plumber',
    pattern: /(geyser|motor|pump|tank|ٹینکی|گیزر|موٹر)/i,
    title: 'Geyser thermostat or water motor fault',
    explanation:
      'Water pressure loss or cold water from a geyser typically needs a thermostat, pilot, or pump seal repair.',
    min: 1200,
    max: 2600,
    urgency: 'today',
  },
  {
    category: 'carpenter',
    pattern: /(door|darwaza|hinge|lock|cabinet|cupboard|wardrobe|wood|lakri|furniture|دروازہ|لکڑی|الماری)/i,
    title: 'Door alignment, hinge, or lock repair',
    explanation:
      'Sticking doors, loose hinges, or jammed locks can usually be fixed on-site with standard carpentry hardware.',
    min: 800,
    max: 1800,
    urgency: 'today',
  },
  {
    category: 'mechanic',
    pattern: /(car|bike|engine|brake|clutch|battery|radiator|tyre|tire|puncture|gaari|gadi|مکینک|گاڑی|بائیک)/i,
    title: 'Vehicle start, battery, or brake issue',
    explanation:
      'On-site inspection of battery terminals, starter relay, or brake pads is recommended before driving.',
    min: 1000,
    max: 2800,
    urgency: 'now',
  },
  {
    category: 'painter',
    pattern: /(paint|wall|deewar|diwar|ceiling|seepage|distemper|polish|rang|رنگ|پینٹ|دیوار)/i,
    title: 'Wall repainting or damp patch treatment',
    explanation:
      'Scraping peeling paint, applying wall putty/primer, and two coats of weather-shield or emulsion paint.',
    min: 2500,
    max: 6500,
    urgency: 'scheduled',
  },
];

function estimateFairPrice(category, text = '') {
  const cleanCat = CATEGORY_BASE_RANGES[category] ? category : 'electrician';
  const matched = ISSUE_RULES.find(
    (r) => r.category === cleanCat && r.pattern.test(text || '')
  );
  if (matched) {
    return {
      priceMin: matched.min,
      priceMax: matched.max,
      title: matched.title,
      explanation: matched.explanation,
      urgencySuggestion: matched.urgency,
    };
  }
  const base = CATEGORY_BASE_RANGES[cleanCat];
  return {
    priceMin: base.min,
    priceMax: base.max,
    title: base.defaultTitle,
    explanation: `Verified ${cleanCat} inspection and repair in Islamabad & Rawalpindi.`,
    urgencySuggestion: 'today',
  };
}

function clampFairPrice(category, text, suggestedMin, suggestedMax) {
  const ref = estimateFairPrice(category, text);
  const hardMin = Math.max(400, Math.round(ref.priceMin * 0.5));
  const hardMax = Math.round(ref.priceMax * 2.5);

  let min = Number.isFinite(Number(suggestedMin))
    ? Math.round(Number(suggestedMin))
    : ref.priceMin;
  let max = Number.isFinite(Number(suggestedMax))
    ? Math.round(Number(suggestedMax))
    : ref.priceMax;

  min = Math.max(hardMin, Math.min(hardMax, min));
  max = Math.max(min + 200, Math.min(hardMax, max));

  // Round to nearest Rs 100 for clean local PKR display
  min = Math.round(min / 100) * 100;
  max = Math.max(min + 200, Math.round(max / 100) * 100);
  return { priceMin: min, priceMax: max };
}

module.exports = {
  CATEGORY_BASE_RANGES,
  ISSUE_RULES,
  estimateFairPrice,
  clampFairPrice,
};
