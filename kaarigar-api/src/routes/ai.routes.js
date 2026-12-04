const express = require('express');
const aiController = require('../controllers/ai.controller');
const validate = require('../middleware/validate');
const { authenticate } = require('../middleware/auth');
const { agentRateLimiter } = require('../middleware/rateLimiter');
const { diagnosisUpload, voiceUpload } = require('../middleware/upload');
const {
  diagnoseSchema,
  translateSchema,
  workerProfileFromVoiceSchema,
  workerJobLineSchema,
} = require('../validators/ai.validator');

const router = express.Router();

router.post(
  '/diagnose',
  authenticate,
  agentRateLimiter,
  diagnosisUpload.fields([
    { name: 'photos', maxCount: 3 },
    { name: 'audio', maxCount: 1 },
  ]),
  validate(diagnoseSchema),
  aiController.diagnose
);

router.post(
  '/transcribe',
  authenticate,
  agentRateLimiter,
  voiceUpload.single('audio'),
  aiController.transcribe
);

router.post(
  '/translate',
  authenticate,
  agentRateLimiter,
  validate(translateSchema),
  aiController.translate
);

router.post(
  '/worker-profile-from-voice',
  authenticate,
  agentRateLimiter,
  voiceUpload.single('audio'),
  validate(workerProfileFromVoiceSchema),
  aiController.workerProfileFromVoice
);

router.post(
  '/worker-job-line',
  authenticate,
  agentRateLimiter,
  validate(workerJobLineSchema),
  aiController.workerJobLine
);

module.exports = router;
