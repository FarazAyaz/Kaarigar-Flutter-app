const aiService = require('../services/ai/aiService');
const AppError = require('../utils/AppError');
const { sendSuccess } = require('../utils/response');

async function diagnose(req, res) {
  const files = req.files || {};
  const photoFiles = Array.isArray(files.photos) ? files.photos : [];
  const audioFile = Array.isArray(files.audio) ? files.audio[0] : null;
  const text = (req.body?.text || '').trim();
  const locale = (req.body?.locale || 'en').trim();

  if (!text && photoFiles.length === 0 && !audioFile) {
    throw new AppError(
      'Please provide a description, at least one photo, or a voice recording.',
      400
    );
  }

  const result = await aiService.diagnoseProblem({
    text,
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
    answers = rawAnswers;
  } else if (typeof rawAnswers === 'string' && rawAnswers.trim()) {
    try {
      const parsed = JSON.parse(rawAnswers);
      if (Array.isArray(parsed)) answers = parsed;
    } catch (_) {
      answers = [rawAnswers];
    }
  }

  const result = await aiService.extractWorkerProfileFromVoice({
    transcript: req.body?.transcript || '',
    answers,
    audioFile: req.file || null,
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

module.exports = {
  diagnose,
  transcribe,
  translate,
  workerProfileFromVoice,
  workerJobLine,
};
