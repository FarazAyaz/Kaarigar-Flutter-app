const fs = require('node:fs');
const path = require('node:path');
const { createWorker } = require('tesseract.js');

/**
 * Node.js Pakistani CNIC OCR & Structured Field Extraction Service.
 *
 * Uses `tesseract.js` (pure JS/WASM Tesseract OCR — zero external API keys,
 * zero Python dependency).
 *
 * Privacy & Security Guarantees:
 * - Never logs raw OCR text or complete CNIC numbers.
 * - Never invents missing or unreadable fields (returns `null`).
 * - Never claims NADRA verification (`nadraVerified: false` always).
 * - Never auto-approves or modifies worker verification status.
 */

const STRICT_CNIC_REGEX = /^\d{5}-\d{7}-\d$/;
const FORMATTED_CNIC_REGEX = /\b(\d{5})\s*[-–—.]\s*(\d{7})\s*[-–—.]\s*(\d)\b/g;
const SPACED_CNIC_REGEX = /\b(\d{5})\s+(\d{7})\s+(\d)\b/g;
const COMPACT_CNIC_REGEX = /\b(\d{5})(\d{7})(\d)\b/g;
const NOISY_CNIC_REGEX =
  /\b([0-9OoIlSsB]{5})\s*[-–—.\s]\s*([0-9OoIlSsB]{7})\s*[-–—.\s]\s*([0-9OoIlSsB])\b/g;

const DATE_REGEX = /\b(\d{1,2})\s*[./-]\s*(\d{1,2})\s*[./-]\s*((?:19|20)\d{2})\b/g;

const CNIC_LABEL_REGEX = /(?:identity\s*(?:number|no\.?)|cnic\s*(?:number|no\.?)?)/i;
const NAME_LABEL_REGEX = /^(?:full\s+|holder\s+)?name\b/i;
const FATHER_HUSBAND_LABEL_REGEX =
  /^(?:father(?:'s|s)?|husband(?:'s|s)?|father\s*\/\s*husband)\s*(?:name)?\b|^(?:s\/o|d\/o|w\/o)\b/i;
const GENDER_LABEL_REGEX = /\bgender\b/i;
const ADDRESS_LABEL_REGEX =
  /(?:present\s*address|permanent\s*address|current\s*address|\baddress\b)/i;

const DOB_LABEL_REGEX = /(?:date\s*of\s*birth|d\.?\s*o\.?\s*b\.?|birth\s*date)/i;
const ISSUE_LABEL_REGEX = /(?:date\s*of\s*issue|issue\s*date|d\.?\s*o\.?\s*i\.?)/i;
const EXPIRY_LABEL_REGEX = /(?:date\s*of\s*expiry|expiry\s*date|d\.?\s*o\.?\s*e\.?|valid\s*upto|valid\s*until)/i;

const EXCLUDED_NAME_PATTERNS = [
  /\bpakistan\b/i,
  /\bislamic\b/i,
  /\brepublic\b/i,
  /\bnational\b/i,
  /\bidentity\b/i,
  /\bcard\b/i,
  /\bnadra\b/i,
  /\bfather\b/i,
  /\bhusband\b/i,
  /\bgender\b/i,
  /\bmale\b/i,
  /\bfemale\b/i,
  /\bcountry\b/i,
  /\bstay\b/i,
  /\bdate\b/i,
  /\bbirth\b/i,
  /\bissue\b/i,
  /\bexpiry\b/i,
  /\bholder\b/i,
  /\bsignature\b/i,
  /\bnumber\b/i,
  /\bcnic\b/i,
  /\blifetime\b/i,
  /\baddress\b/i,
  /\bpresent\b/i,
  /\bpermanent\b/i,
  /\bregistrar\b/i,
  /\bgeneral\b/i,
  /\bauthority\b/i,
  /\bissuing\b/i,
  /\bspecimen\b/i,
  /\bislamabad\b/i,
  /\brawalpindi\b/i,
  /\blahore\b/i,
  /\bkarachi\b/i,
  /\bpeshawar\b/i,
  /\bquetta\b/i,
  /\btehsil\b/i,
  /\bdistrict\b/i,
  /\bsector\b/i,
  /\bcolony\b/i,
  /\bhouse\b/i,
  /\bstreet\b/i,
];

function maskCnic(value) {
  if (!value || typeof value !== 'string') return '***';
  const trimmed = value.trim();
  if (trimmed.length >= 15) {
    return `${trimmed.slice(0, 5)}-*******-${trimmed.slice(-1)}`;
  }
  return '***';
}

function fixOcrDigits(raw) {
  return String(raw || '')
    .replace(/[Oo]/g, '0')
    .replace(/[Il]/g, '1')
    .replace(/[Ss]/g, '5')
    .replace(/B/g, '8');
}

function cleanAsciiFieldLine(line) {
  return String(line || '')
    // Strip Urdu/Arabic script and noisy box/pipe borders that sit beside English labels
    .replace(/[\u0600-\u06FF]+/g, ' ')
    .replace(/^[\s|:;.,\-_•*]+|[\s|:;.,\-_•*]+$/g, '')
    .replace(/\s{2,}/g, ' ')
    .trim();
}

function isAnyFieldLabel(line) {
  const cleaned = cleanAsciiFieldLine(line);
  if (!cleaned) return false;
  return (
    NAME_LABEL_REGEX.test(cleaned) ||
    FATHER_HUSBAND_LABEL_REGEX.test(cleaned) ||
    GENDER_LABEL_REGEX.test(cleaned) ||
    CNIC_LABEL_REGEX.test(cleaned) ||
    DOB_LABEL_REGEX.test(cleaned) ||
    ISSUE_LABEL_REGEX.test(cleaned) ||
    EXPIRY_LABEL_REGEX.test(cleaned) ||
    ADDRESS_LABEL_REGEX.test(cleaned)
  );
}

function isValidPersonName(candidate) {
  const cleaned = cleanAsciiFieldLine(candidate);
  if (cleaned.length < 3 || cleaned.length > 55) return false;
  if (/\d/.test(cleaned)) return false;
  if (!/^[A-Za-z][A-Za-z\s.'\-]{1,53}[A-Za-z]$/.test(cleaned)) return false;
  if (EXCLUDED_NAME_PATTERNS.some((p) => p.test(cleaned))) return false;
  const words = cleaned.split(/\s+/).filter(Boolean);
  return words.length >= 1 && words.length <= 5;
}

function toTitleCase(input) {
  return (input || '')
    .trim()
    .split(/\s+/)
    .map((word) => {
      if (!word) return '';
      if (word.length === 1) return word.toUpperCase();
      return `${word[0].toUpperCase()}${word.slice(1).toLowerCase()}`;
    })
    .join(' ');
}

function normalizeDateParts(dayRaw, monthRaw, yearRaw) {
  const d = Number.parseInt(dayRaw, 10);
  const m = Number.parseInt(monthRaw, 10);
  const y = Number.parseInt(yearRaw, 10);
  if (Number.isNaN(d) || Number.isNaN(m) || Number.isNaN(y)) return null;
  if (d < 1 || d > 31 || m < 1 || m > 12 || y < 1920 || y > 2099) return null;
  return {
    formatted: `${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}/${y}`,
    sortKey: y * 10000 + m * 100 + d,
    year: y,
  };
}

function extractFirstDateInString(str) {
  if (!str) return null;
  DATE_REGEX.lastIndex = 0;
  const m = DATE_REGEX.exec(str);
  if (!m) return null;
  return normalizeDateParts(m[1], m[2], m[3]);
}

function extractAllDates(text) {
  const seen = new Set();
  const out = [];
  DATE_REGEX.lastIndex = 0;
  let match = DATE_REGEX.exec(text || '');
  while (match) {
    const parsed = normalizeDateParts(match[1], match[2], match[3]);
    if (parsed && !seen.has(parsed.formatted)) {
      seen.add(parsed.formatted);
      out.push(parsed);
    }
    match = DATE_REGEX.exec(text || '');
  }
  return out;
}

function extractLabeledDate(lines, labelRegex) {
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i];
    if (!labelRegex.test(line)) continue;

    // Look on the same line right after the label first
    const afterLabel = line.replace(labelRegex, ' ');
    const sameLine = extractFirstDateInString(afterLabel);
    if (sameLine) return sameLine.formatted;

    // If multiple date labels share the same row (e.g. "Date of Birth  Date of Issue  Date of Expiry"),
    // do not blindly assign the first date of the next row to Issue/Expiry.
    const labelCountOnLine = [
      DOB_LABEL_REGEX.test(line),
      ISSUE_LABEL_REGEX.test(line),
      EXPIRY_LABEL_REGEX.test(line),
    ].filter(Boolean).length;
    if (labelCountOnLine > 1) {
      continue;
    }

    // Look on the next 1-2 lines (vertical CNIC layout)
    for (let offset = 1; offset <= 2 && i + offset < lines.length; offset += 1) {
      const nextLine = lines[i + offset];
      if (
        DOB_LABEL_REGEX.test(nextLine) ||
        ISSUE_LABEL_REGEX.test(nextLine) ||
        EXPIRY_LABEL_REGEX.test(nextLine)
      ) {
        break;
      }
      const nextDates = extractAllDates(nextLine);
      if (nextDates.length === 1) return nextDates[0].formatted;
      if (nextDates.length > 1) break;
    }
  }
  return null;
}

function isPlausiblePakistaniCnic(formatted) {
  if (!STRICT_CNIC_REGEX.test(formatted)) return false;
  // Province/region prefixes in Pakistan are 1..9 (never 0)
  if (formatted.startsWith('0')) return false;
  return true;
}

function extractCnicNumber(text, lines) {
  // Prefer candidates found on or immediately after the Identity Number / CNIC label
  const labeledLines = [];
  for (let i = 0; i < lines.length; i += 1) {
    if (CNIC_LABEL_REGEX.test(lines[i])) {
      labeledLines.push(lines[i]);
      if (i + 1 < lines.length) labeledLines.push(lines[i + 1]);
    }
  }

  const searchBlocks = [
    ...(labeledLines.length > 0 ? [labeledLines.join('\n')] : []),
    text,
  ];

  for (const block of searchBlocks) {
    FORMATTED_CNIC_REGEX.lastIndex = 0;
    let m = FORMATTED_CNIC_REGEX.exec(block);
    while (m) {
      const candidate = `${m[1]}-${m[2]}-${m[3]}`;
      if (isPlausiblePakistaniCnic(candidate)) {
        return { cnicNumber: candidate, cnicConf: 0.96 };
      }
      m = FORMATTED_CNIC_REGEX.exec(block);
    }

    SPACED_CNIC_REGEX.lastIndex = 0;
    m = SPACED_CNIC_REGEX.exec(block);
    while (m) {
      const candidate = `${m[1]}-${m[2]}-${m[3]}`;
      if (isPlausiblePakistaniCnic(candidate)) {
        return { cnicNumber: candidate, cnicConf: 0.86 };
      }
      m = SPACED_CNIC_REGEX.exec(block);
    }

    COMPACT_CNIC_REGEX.lastIndex = 0;
    m = COMPACT_CNIC_REGEX.exec(block);
    while (m) {
      const candidate = `${m[1]}-${m[2]}-${m[3]}`;
      if (isPlausiblePakistaniCnic(candidate)) {
        return { cnicNumber: candidate, cnicConf: 0.78 };
      }
      m = COMPACT_CNIC_REGEX.exec(block);
    }

    NOISY_CNIC_REGEX.lastIndex = 0;
    m = NOISY_CNIC_REGEX.exec(block);
    while (m) {
      const rawJoined = `${m[1]}${m[2]}${m[3]}`;
      const realDigitCount = (rawJoined.match(/\d/g) || []).length;
      if (realDigitCount >= 9) {
        const candidate = `${fixOcrDigits(m[1])}-${fixOcrDigits(m[2])}-${fixOcrDigits(m[3])}`;
        if (isPlausiblePakistaniCnic(candidate)) {
          return { cnicNumber: candidate, cnicConf: 0.7 };
        }
      }
      m = NOISY_CNIC_REGEX.exec(block);
    }
  }

  return { cnicNumber: null, cnicConf: 0 };
}

function extractGender(lines) {
  for (let i = 0; i < lines.length; i += 1) {
    const cleaned = cleanAsciiFieldLine(lines[i]);
    if (!GENDER_LABEL_REGEX.test(cleaned)) continue;
    const windowText = [cleaned, cleanAsciiFieldLine(lines[i + 1] || '')].join(' ');
    if (/\bfemale\b|\bF\b/.test(windowText)) return 'Female';
    if (/\bmale\b|\bM\b/.test(windowText)) return 'Male';
  }
  return null;
}

/**
 * Parses Pakistani CNIC FRONT-side OCR text.
 * Extracts only front-side fields: fullName, fatherOrHusbandName, gender,
 * cnicNumber, dateOfBirth, issueDate, expiryDate.
 */
function parseCnicFrontText(rawText) {
  const normalizedText = String(rawText || '').replace(/\r\n/g, '\n').trim();
  if (!normalizedText) {
    return {
      fullName: null,
      fatherOrHusbandName: null,
      gender: null,
      cnicNumber: null,
      dateOfBirth: null,
      issueDate: null,
      expiryDate: null,
      address: null,
      rawText: '',
      confidence: 0,
      cnicConf: 0,
      nameConf: 0,
    };
  }

  const lines = normalizedText
    .split('\n')
    .map((l) => l.trim())
    .filter(Boolean);

  // 1. CNIC Number (strict 5-7-1)
  const { cnicNumber, cnicConf } = extractCnicNumber(normalizedText, lines);

  // 2. Father / Husband Name (matched first so we never confuse it with Full Name)
  let fatherOrHusbandName = null;
  let fatherLabelIndex = -1;
  let fatherValueIndex = -1;
  for (let i = 0; i < lines.length; i += 1) {
    const cleaned = cleanAsciiFieldLine(lines[i]);
    const match = cleaned.match(FATHER_HUSBAND_LABEL_REGEX);
    if (!match) continue;
    fatherLabelIndex = i;
    const inlineVal = cleanAsciiFieldLine(cleaned.replace(FATHER_HUSBAND_LABEL_REGEX, ' '));
    if (isValidPersonName(inlineVal)) {
      fatherOrHusbandName = toTitleCase(inlineVal);
      fatherValueIndex = i;
      break;
    }
    for (let offset = 1; offset <= 2 && i + offset < lines.length; offset += 1) {
      const nextRaw = cleanAsciiFieldLine(lines[i + offset]);
      if (!nextRaw) continue;
      if (isAnyFieldLabel(nextRaw)) break;
      if (isValidPersonName(nextRaw)) {
        fatherOrHusbandName = toTitleCase(nextRaw);
        fatherValueIndex = i + offset;
        break;
      }
    }
    if (fatherOrHusbandName) break;
  }

  // 3. Full Name (strictly exclude father/husband lines)
  let fullName = null;
  let nameConf = 0;
  for (let i = 0; i < lines.length; i += 1) {
    if (i === fatherLabelIndex || i === fatherValueIndex) continue;
    const cleaned = cleanAsciiFieldLine(lines[i]);
    if (/\b(father|husband|s\/o|d\/o|w\/o)\b/i.test(cleaned)) continue;
    if (!NAME_LABEL_REGEX.test(cleaned)) continue;

    const inlineVal = cleanAsciiFieldLine(cleaned.replace(NAME_LABEL_REGEX, ' '));
    if (isValidPersonName(inlineVal)) {
      fullName = toTitleCase(inlineVal);
      nameConf = 0.92;
      break;
    }
    for (let offset = 1; offset <= 2 && i + offset < lines.length; offset += 1) {
      const idx = i + offset;
      if (idx === fatherLabelIndex || idx === fatherValueIndex) break;
      const nextRaw = cleanAsciiFieldLine(lines[idx]);
      if (!nextRaw) continue;
      if (isAnyFieldLabel(nextRaw)) break;
      if (isValidPersonName(nextRaw)) {
        fullName = toTitleCase(nextRaw);
        nameConf = 0.88;
        break;
      }
    }
    if (fullName) break;
  }

  // Safe fallback for Full Name ONLY before father/gender/identity section
  if (!fullName) {
    const stopIdx = fatherLabelIndex !== -1 ? fatherLabelIndex : lines.length;
    for (let i = 0; i < stopIdx; i += 1) {
      const cleaned = cleanAsciiFieldLine(lines[i]);
      if (
        isValidPersonName(cleaned) &&
        cleaned.split(/\s+/).length >= 2 &&
        toTitleCase(cleaned) !== fatherOrHusbandName
      ) {
        fullName = toTitleCase(cleaned);
        nameConf = 0.62;
        break;
      }
    }
  }

  // 4. Gender
  const gender = extractGender(lines);

  // 5. Dates (DOB, Issue Date, Expiry Date)
  let dateOfBirth = extractLabeledDate(lines, DOB_LABEL_REGEX);
  let issueDate = extractLabeledDate(lines, ISSUE_LABEL_REGEX);
  let expiryDate = extractLabeledDate(lines, EXPIRY_LABEL_REGEX);

  if (!expiryDate && /\blifetime\b/i.test(normalizedText)) {
    expiryDate = 'Lifetime';
  }

  const allDates = extractAllDates(normalizedText);
  if ((!dateOfBirth || !issueDate || !expiryDate) && allDates.length >= 3) {
    const sorted = [...allDates].sort((a, b) => a.sortKey - b.sortKey);
    const oldest = sorted[0];
    const middle = sorted[1];
    const latest = sorted[sorted.length - 1];
    if (oldest.year <= 2012 && oldest.year < middle.year && middle.year <= latest.year) {
      if (!dateOfBirth) dateOfBirth = oldest.formatted;
      if (!issueDate) issueDate = middle.formatted;
      if (!expiryDate) expiryDate = latest.formatted;
    }
  }

  return {
    fullName,
    fatherOrHusbandName,
    gender,
    cnicNumber,
    dateOfBirth,
    issueDate,
    expiryDate,
    address: null,
    rawText: normalizedText,
    cnicConf,
    nameConf,
  };
}

/**
 * Parses Pakistani CNIC BACK-side OCR text.
 * Extracts address (and secondary CNIC/dates only if front side missed them).
 * Never extracts or overwrites fullName or fatherOrHusbandName.
 */
function parseCnicBackText(rawText) {
  const normalizedText = String(rawText || '').replace(/\r\n/g, '\n').trim();
  if (!normalizedText) {
    return { address: null, cnicNumber: null, rawText: '' };
  }

  const lines = normalizedText
    .split('\n')
    .map((l) => l.trim())
    .filter(Boolean);

  const addressParts = [];
  for (let i = 0; i < lines.length; i += 1) {
    const cleaned = cleanAsciiFieldLine(lines[i]);
    if (!ADDRESS_LABEL_REGEX.test(cleaned)) continue;

    const inline = cleanAsciiFieldLine(cleaned.replace(ADDRESS_LABEL_REGEX, ' '));
    if (inline.length >= 5 && !/\b(registrar|nadra|pakistan)\b/i.test(inline)) {
      addressParts.push(inline);
    }
    for (let offset = 1; offset <= 3 && i + offset < lines.length; offset += 1) {
      const next = cleanAsciiFieldLine(lines[i + offset]);
      if (!next) continue;
      if (
        ADDRESS_LABEL_REGEX.test(next) ||
        /\b(registrar|general|signature|nadra|identity)\b/i.test(next) ||
        FORMATTED_CNIC_REGEX.test(next)
      ) {
        break;
      }
      if (next.length >= 4 && /[A-Za-z]/.test(next)) {
        addressParts.push(next);
      }
    }
    if (addressParts.length > 0) break;
  }

  // Fallback: collect meaningful address-like lines (House/Street/Sector/Mohallah/City)
  if (addressParts.length === 0) {
    for (const rawLine of lines) {
      const cleaned = cleanAsciiFieldLine(rawLine);
      if (
        cleaned.length >= 8 &&
        /[A-Za-z]/.test(cleaned) &&
        /\b(house|h\.?no|st\.?|street|sector|phase|block|colony|mohallah|chak|town|tehsil|dist|islamabad|rawalpindi|lahore|karachi|peshawar|quetta|multan|faisalabad)\b/i.test(
          cleaned
        ) &&
        !/\b(registrar|general|nadra|islamic|republic)\b/i.test(cleaned)
      ) {
        addressParts.push(cleaned);
      }
    }
  }

  const address =
    addressParts.length > 0
      ? [...new Set(addressParts)].join(', ').slice(0, 220)
      : null;

  const { cnicNumber } = extractCnicNumber(normalizedText, lines);
  return {
    address,
    cnicNumber,
    rawText: normalizedText,
  };
}

function buildFinalOcrResponse({
  frontParsed,
  backParsed = null,
  frontConfidence = null,
  backConfidence = null,
}) {
  const fullName = frontParsed.fullName || null;
  const fatherOrHusbandName = frontParsed.fatherOrHusbandName || null;
  const gender = frontParsed.gender || null;
  const cnicNumber = frontParsed.cnicNumber || backParsed?.cnicNumber || null;
  const dateOfBirth = frontParsed.dateOfBirth || null;
  const issueDate = frontParsed.issueDate || null;
  const expiryDate = frontParsed.expiryDate || null;
  const address = backParsed?.address || null;

  const combinedRawText = [frontParsed.rawText, backParsed?.rawText]
    .filter(Boolean)
    .join('\n')
    .trim();

  if (!combinedRawText) {
    return {
      fullName: null,
      fatherOrHusbandName: null,
      gender: null,
      cnicNumber: null,
      dateOfBirth: null,
      issueDate: null,
      expiryDate: null,
      address: null,
      rawText: '',
      confidence: 0,
      missingFields: [
        'fullName',
        'fatherOrHusbandName',
        'cnicNumber',
        'dateOfBirth',
        'issueDate',
        'expiryDate',
      ],
      warnings: [
        'No readable text detected. Hold the CNIC flat in bright light and retake the photo.',
      ],
      nadraVerified: false,
      disclaimer:
        'OCR extracts printed text only and does NOT verify identity with NADRA. Admin manual review is required.',
    };
  }

  const missingFields = [];
  if (!fullName) missingFields.push('fullName');
  if (!fatherOrHusbandName) missingFields.push('fatherOrHusbandName');
  if (!cnicNumber) missingFields.push('cnicNumber');
  if (!dateOfBirth) missingFields.push('dateOfBirth');
  if (!issueDate) missingFields.push('issueDate');
  if (!expiryDate) missingFields.push('expiryDate');

  const extractedCount = 6 - missingFields.length;
  const cnicConf = frontParsed.cnicConf || (cnicNumber ? 0.8 : 0);
  const nameConf = frontParsed.nameConf || 0;

  let confidence = 0.2;
  if (cnicNumber && fullName) {
    confidence = Math.min(
      0.98,
      Number((cnicConf * 0.5 + nameConf * 0.3 + (extractedCount / 6) * 0.2).toFixed(2))
    );
  } else if (cnicNumber) {
    confidence = Number((cnicConf * 0.65).toFixed(2));
  } else if (fullName) {
    confidence = Number((nameConf * 0.5).toFixed(2));
  }

  const warnings = [];
  const lowOcrQuality =
    typeof frontConfidence === 'number' &&
    frontConfidence < 0.35 &&
    !cnicNumber &&
    !fullName;

  if (lowOcrQuality) {
    warnings.push(
      'Image appears blurry, dark, or unrelated to a CNIC. Please upload a clear, well-lit close-up photo of the CNIC front side.'
    );
  } else {
    if (!cnicNumber) {
      warnings.push(
        'Could not detect a 5-7-1 CNIC number. Please enter it manually or retake a clearer photo.'
      );
    }
    if (!fullName) {
      warnings.push(
        'Could not read full name clearly. Please verify or enter manually.'
      );
    }
    if (missingFields.length > 0 && (cnicNumber || fullName)) {
      warnings.push(
        `Some fields could not be read automatically (${missingFields.join(', ')}). Review and fill in any missing fields before submitting.`
      );
    }
  }

  return {
    fullName,
    fatherOrHusbandName,
    gender,
    cnicNumber,
    dateOfBirth,
    issueDate,
    expiryDate,
    address,
    rawText: combinedRawText,
    confidence,
    missingFields,
    warnings,
    nadraVerified: false,
    ocrRawConfidence: frontConfidence ?? backConfidence ?? null,
    disclaimer:
      'OCR extracts printed text only and does NOT verify identity with NADRA. Admin manual review is required.',
  };
}

/**
 * Pure parser for Pakistani CNIC OCR text (backward-compatible single-text helper).
 */
function parseCnicText(rawText) {
  const frontParsed = parseCnicFrontText(rawText);
  const backParsed = parseCnicBackText(rawText);
  return buildFinalOcrResponse({ frontParsed, backParsed });
}

// Reusable lazy Tesseract.js worker + serialized queue (prevents memory spikes)
let workerPromise = null;
let ocrQueue = Promise.resolve();

async function getTesseractWorker() {
  if (!workerPromise) {
    const cacheDir = path.resolve(__dirname, '../../.tesseract-cache');
    fs.mkdirSync(cacheDir, { recursive: true });
    workerPromise = createWorker('eng', 1, {
      cachePath: cacheDir,
      // Silent logger: never print OCR text or CNIC numbers to server logs
      logger: () => {},
    }).catch((err) => {
      workerPromise = null;
      throw err;
    });
  }
  return workerPromise;
}

function runSingleOcr(filePath) {
  const job = async () => {
    const worker = await getTesseractWorker();
    const result = await worker.recognize(filePath, { rotateAuto: true });
    return {
      text: (result?.data?.text || '').trim(),
      ocrConfidence:
        typeof result?.data?.confidence === 'number'
          ? Number((result.data.confidence / 100).toFixed(2))
          : null,
    };
  };
  const next = ocrQueue.then(job, job);
  ocrQueue = next.catch(() => {});
  return next;
}

/**
 * Runs Node.js Tesseract.js OCR on uploaded CNIC front (and optional back) image
 * separately, then merges front + back fields cleanly without overwriting.
 */
async function scanCnicImages({ frontFilePath, backFilePath = null }) {
  if (!frontFilePath || !fs.existsSync(frontFilePath)) {
    throw new Error('CNIC front image file is missing.');
  }

  const frontResult = await runSingleOcr(frontFilePath);
  let backResult = { text: '', ocrConfidence: null };
  if (backFilePath && fs.existsSync(backFilePath)) {
    backResult = await runSingleOcr(backFilePath);
  }

  const frontParsed = parseCnicFrontText(frontResult.text);
  const backParsed = backResult.text ? parseCnicBackText(backResult.text) : null;

  const merged = buildFinalOcrResponse({
    frontParsed,
    backParsed,
    frontConfidence: frontResult.ocrConfidence,
    backConfidence: backResult.ocrConfidence,
  });

  return {
    ...merged,
    frontText: frontResult.text || null,
    backText: backResult.text || null,
    ocrEngine: 'tesseract.js',
  };
}

async function terminateTesseractWorker() {
  if (workerPromise) {
    try {
      const w = await workerPromise;
      await w.terminate();
    } catch (_) {}
    workerPromise = null;
  }
}

module.exports = {
  parseCnicText,
  parseCnicFrontText,
  parseCnicBackText,
  scanCnicImages,
  terminateTesseractWorker,
  maskCnic,
};
