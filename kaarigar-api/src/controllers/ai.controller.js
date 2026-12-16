const aiService = require('../services/ai/aiService');
const { estimateFairPriceForJob } = require('../services/ai/priceEstimator.service');
const AppError = require('../utils/AppError');
const { sendSuccess } = require('../utils/response');

async function diagnose(req, res) {
  const files = req.files || {};
  const photoFiles = Array.isArray(files.photos) ? files.photos : [];
  const audioFile = Array.isArray(files.audio) ? files.audio[0] : null;
  const text = (req.body?.text || '').trim();
  const locale = (req.body?.locale || 'en').trim();
  const categoryHint = (req.body?.categoryHint || '').trim() || null;

  const rawAnswers = req.body?.answers;
  let answers = [];
  if (Array.isArray(rawAnswers)) {
    answers = rawAnswers.map((a) => String(a || '').trim()).filter(Boolean);
  } else if (typeof rawAnswers === 'string' && rawAnswers.trim()) {
    try {
      const parsed = JSON.parse(rawAnswers);
      if (Array.isArray(parsed)) {
        answers = parsed.map((a) => String(a || '').trim()).filter(Boolean);
      } else {
        answers = [rawAnswers.trim()];
      }
    } catch (_) {
      answers = [rawAnswers.trim()];
    }
  }

  if (!text && answers.length === 0 && photoFiles.length === 0 && !audioFile) {
    throw new AppError(
      'Please describe your problem, add a photo, or record a voice note.',
      400
    );
  }

  const result = await aiService.diagnoseProblem({
    text,
    answers,
    categoryHint,
    photoFiles,
    audioFile,
    locale,
    userId: req.user?.id || null,
  });

  return sendSuccess(res, result, 200);
}

async function transcribe(req, res) {
  if (!req.file && !req.body?.hintText) {
    throw new AppError('Please attach an audio file to transcribe.', 400);
  }
  const result = await aiService.transcribeAudio({
    filePath: req.file?.path || null,
    mimeType: req.file?.mimetype || null,
    hintText: req.body?.hintText || '',
    locale: (req.body?.locale || 'ur-PK').trim(),
    userId: req.user?.id || null,
  });
  return sendSuccess(res, result, 200);
}

async function translate(req, res) {
  const result = await aiService.translateText({
    text: req.body.text,
    from: req.body.from,
    to: req.body.to,
    userId: req.user?.id || null,
  });
  return sendSuccess(res, result, 200);
}

async function workerProfileFromVoice(req, res) {
  const rawAnswers = req.body?.answers;
  let answers = [];
  if (Array.isArray(rawAnswers)) {
    answers = rawAnswers.map((a) => String(a || '').trim()).filter(Boolean);
  } else if (typeof rawAnswers === 'string' && rawAnswers.trim()) {
    try {
      const parsed = JSON.parse(rawAnswers);
      if (Array.isArray(parsed)) {
        answers = parsed.map((a) => String(a || '').trim()).filter(Boolean);
      } else {
        answers = [rawAnswers.trim()];
      }
    } catch (_) {
      answers = [rawAnswers.trim()];
    }
  }

  const transcript = (req.body?.transcript || '').trim();
  const locale = (req.body?.locale || 'ur-PK').trim();

  if (!transcript && answers.length === 0 && !req.file) {
    throw new AppError(
      'Please speak, record audio, or type your introduction first.',
      400
    );
  }

  const result = await aiService.extractWorkerProfileFromVoice({
    transcript,
    answers,
    audioFile: req.file || null,
    locale,
    userId: req.user?.id || null,
  });

  return sendSuccess(res, result, 200);
}

async function workerJobLine(req, res) {
  const result = await aiService.getWorkerJobLine(req.body.workerId, {
    userId: req.user?.id || null,
  });
  if (!result) {
    throw new AppError('Worker profile not found.', 404);
  }
  return sendSuccess(res, result, 200);
}

async function estimatePrice(req, res) {
  const result = await estimateFairPriceForJob({
    category: req.body.category,
    problemDescription: req.body.problemDescription || '',
    diagnosisTitle: req.body.diagnosisTitle || '',
    diagnosisSummary: req.body.diagnosisSummary || '',
    city: req.body.city || '',
    area: req.body.area || '',
    complexity: req.body.complexity || null,
    materialsProvidedByCustomer:
      typeof req.body.materialsProvidedByCustomer === 'boolean'
        ? req.body.materialsProvidedByCustomer
        : null,
    answers: Array.isArray(req.body.answers) ? req.body.answers : [],
    locale: req.body.locale || 'en',
  });
  return sendSuccess(res, result, 200);
}

module.exports = {
  diagnose,
  transcribe,
  translate,
  workerProfileFromVoice,
  workerJobLine,
  estimatePrice,
};
