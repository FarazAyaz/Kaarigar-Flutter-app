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
const FORMATTED_CNIC_REGEX = /\b(\d{5})\s*[-–—]\s*(\d{7})\s*[-–—]\s*(\d)\b/;
const SPACED_CNIC_REGEX = /\b(\d{5})\s+(\d{7})\s+(\d)\b/;
const COMPACT_CNIC_REGEX = /\b(\d{5})(\d{7})(\d)\b/;
const NOISY_CNIC_REGEX =
  /\b([0-9OoIlSsB]{5})\s*[-–—\s]\s*([0-9OoIlSsB]{7})\s*[-–—\s]\s*([0-9OoIlSsB])\b/;

const DATE_REGEX = /\b(\d{1,2})\s*[./-]\s*(\d{1,2})\s*[./-]\s*((?:19|20)\d{2})\b/g;

const NAME_LABEL_REGEX = /^(?:full\s+|holder\s+)?name\s*[:\-]?\s*(.*)$/i;
const FATHER_HUSBAND_LABEL_REGEX =
  /^(?:father(?:'s|s)?|husband(?:'s|s)?|father\s*\/\s*husband)\s*(?:name)?\s*[:\-]?\s*(.*)$|^(?:s\/o|d\/o|w\/o)\s*[:\-]?\s*(.*)$/i;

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
  /\bislamabad\b/i,
  /\brawalpindi\b/i,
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

function isValidPersonName(candidate) {
  const cleaned = (candidate || '').trim();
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

    // Look on the same line after the label first
    const afterLabel = line.replace(labelRegex, ' ');
    const sameLine = extractFirstDateInString(afterLabel);
    if (sameLine) return sameLine.formatted;

    // Look on the next 1-2 lines (CNIC cards often print label above date)
    for (let offset = 1; offset <= 2 && i + offset < lines.length; offset += 1) {
      const nextLine = lines[i + offset];
      if (
        DOB_LABEL_REGEX.test(nextLine) ||
        ISSUE_LABEL_REGEX.test(nextLine) ||
        EXPIRY_LABEL_REGEX.test(nextLine)
      ) {
        break;
      }
      const nextDate = extractFirstDateInString(nextLine);
      if (nextDate) return nextDate.formatted;
    }
  }
  return null;
}

/**
 * Pure parser for Pakistani CNIC OCR text (front + optional back).
 * Extracts available fields and returns `null` for any field not clearly found.
 */
function parseCnicText(rawText) {
  const normalizedText = String(rawText || '').replace(/\r\n/g, '\n').trim();
  if (!normalizedText) {
    return {
      fullName: null,
      fatherOrHusbandName: null,
      cnicNumber: null,
      dateOfBirth: null,
      issueDate: null,
      expiryDate: null,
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

  const lines = normalizedText
    .split('\n')
    .map((l) => l.trim())
    .filter(Boolean);

  // 1. CNIC Number (strict 5-7-1)
  let cnicNumber = null;
  let cnicConf = 0;
  const formattedMatch = normalizedText.match(FORMATTED_CNIC_REGEX);
  if (formattedMatch) {
    cnicNumber = `${formattedMatch[1]}-${formattedMatch[2]}-${formattedMatch[3]}`;
    cnicConf = 0.96;
  } else {
    const spacedMatch = normalizedText.match(SPACED_CNIC_REGEX);
    if (spacedMatch) {
      cnicNumber = `${spacedMatch[1]}-${spacedMatch[2]}-${spacedMatch[3]}`;
      cnicConf = 0.86;
    } else {
      const compactMatch = normalizedText.match(COMPACT_CNIC_REGEX);
      if (compactMatch) {
        cnicNumber = `${compactMatch[1]}-${compactMatch[2]}-${compactMatch[3]}`;
        cnicConf = 0.78;
      } else {
        const noisyMatch = normalizedText.match(NOISY_CNIC_REGEX);
        if (noisyMatch) {
          const candidate = `${fixOcrDigits(noisyMatch[1])}-${fixOcrDigits(noisyMatch[2])}-${fixOcrDigits(noisyMatch[3])}`;
          if (STRICT_CNIC_REGEX.test(candidate)) {
            cnicNumber = candidate;
            cnicConf = 0.7;
          }
        }
      }
    }
  }

  // 2. Father / Husband Name
  let fatherOrHusbandName = null;
  let fatherLineIndex = -1;
  for (let i = 0; i < lines.length; i += 1) {
    const match = lines[i].match(FATHER_HUSBAND_LABEL_REGEX);
    if (!match) continue;
    const inlineVal = (match[1] || match[2] || '').trim();
    if (isValidPersonName(inlineVal)) {
      fatherOrHusbandName = toTitleCase(inlineVal);
      fatherLineIndex = i;
      break;
    }
    if (i + 1 < lines.length && isValidPersonName(lines[i + 1])) {
      fatherOrHusbandName = toTitleCase(lines[i + 1]);
      fatherLineIndex = i + 1;
      break;
    }
  }

  // 3. Full Name (skip father/husband lines)
  let fullName = null;
  let nameConf = 0;
  for (let i = 0; i < lines.length; i += 1) {
    if (i === fatherLineIndex) continue;
    if (/\b(father|husband)\b/i.test(lines[i])) continue;
    const match = lines[i].match(NAME_LABEL_REGEX);
    if (!match) continue;
    const inlineVal = (match[1] || '').trim();
    if (isValidPersonName(inlineVal)) {
      fullName = toTitleCase(inlineVal);
      nameConf = 0.92;
      break;
    }
    if (
      i + 1 < lines.length &&
      i + 1 !== fatherLineIndex &&
      isValidPersonName(lines[i + 1])
    ) {
      fullName = toTitleCase(lines[i + 1]);
      nameConf = 0.88;
      break;
    }
  }

  // Fallback for Full Name only if unlabeled clean 2-4 word line exists (and isn't father name)
  if (!fullName) {
    for (let i = 0; i < lines.length; i += 1) {
      if (i === fatherLineIndex) continue;
      if (
        isValidPersonName(lines[i]) &&
        lines[i].split(/\s+/).length >= 2 &&
        toTitleCase(lines[i]) !== fatherOrHusbandName
      ) {
        fullName = toTitleCase(lines[i]);
        nameConf = 0.65;
        break;
      }
    }
  }

  // 4. Dates (DOB, Issue Date, Expiry Date)
  let dateOfBirth = extractLabeledDate(lines, DOB_LABEL_REGEX);
  let issueDate = extractLabeledDate(lines, ISSUE_LABEL_REGEX);
  let expiryDate = extractLabeledDate(lines, EXPIRY_LABEL_REGEX);

  if (!expiryDate && /\blifetime\b/i.test(normalizedText)) {
    expiryDate = 'Lifetime';
  }

  // If 3 distinct valid dates appear on the card without clear labels, assign chronologically
  const allDates = extractAllDates(normalizedText);
  if ((!dateOfBirth || !issueDate || !expiryDate) && allDates.length >= 3) {
    const sorted = [...allDates].sort((a, b) => a.sortKey - b.sortKey);
    const oldest = sorted[0];
    const middle = sorted[1];
    const latest = sorted[sorted.length - 1];
    if (oldest.year < middle.year && middle.year <= latest.year) {
      if (!dateOfBirth) dateOfBirth = oldest.formatted;
      if (!issueDate) issueDate = middle.formatted;
      if (!expiryDate) expiryDate = latest.formatted;
    }
  }

  const missingFields = [];
  if (!fullName) missingFields.push('fullName');
  if (!fatherOrHusbandName) missingFields.push('fatherOrHusbandName');
  if (!cnicNumber) missingFields.push('cnicNumber');
  if (!dateOfBirth) missingFields.push('dateOfBirth');
  if (!issueDate) missingFields.push('issueDate');
  if (!expiryDate) missingFields.push('expiryDate');

  const extractedCount = 6 - missingFields.length;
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
  if (!cnicNumber) {
    warnings.push('Could not detect a 5-7-1 CNIC number. Please enter it manually or retake a clearer photo.');
  }
  if (!fullName) {
    warnings.push('Could not read full name clearly. Please verify or enter manually.');
  }
  if (missingFields.length > 0 && (cnicNumber || fullName)) {
    warnings.push(
      `Some fields could not be read automatically (${missingFields.join(', ')}). Review and fill in any missing fields before submitting.`
    );
  }

  return {
    fullName,
    fatherOrHusbandName,
    cnicNumber,
    dateOfBirth,
    issueDate,
    expiryDate,
    rawText: normalizedText,
    confidence,
    missingFields,
    warnings,
    nadraVerified: false,
    disclaimer:
      'OCR extracts printed text only and does NOT verify identity with NADRA. Admin manual review is required.',
  };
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
    const result = await worker.recognize(filePath);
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
 * Runs Node.js Tesseract.js OCR on uploaded CNIC front (and optional back) image.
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

  const combinedText = [frontResult.text, backResult.text]
    .filter(Boolean)
    .join('\n')
    .trim();

  const parsed = parseCnicText(combinedText);

  return {
    ...parsed,
    frontText: frontResult.text || null,
    backText: backResult.text || null,
    ocrEngine: 'tesseract.js',
    ocrRawConfidence: frontResult.ocrConfidence,
  };
}

module.exports = {
  parseCnicText,
  scanCnicImages,
  maskCnic,
};
