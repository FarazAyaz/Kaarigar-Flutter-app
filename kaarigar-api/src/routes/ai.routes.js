const express = require('express');
const { Role } = require('@prisma/client');
const aiController = require('../controllers/ai.controller');
const validate = require('../middleware/validate');
const { authenticate, authorize } = require('../middleware/auth');
const { agentRateLimiter } = require('../middleware/rateLimiter');
const { diagnosisUpload, voiceUpload } = require('../middleware/upload');
const {
  diagnoseSchema,
  translateSchema,
  workerProfileFromVoiceSchema,
  workerJobLineSchema,
  estimatePriceSchema,
  analyzeReviewsSchema,
  reviewInsightsQuerySchema,
} = require('../validators/ai.validator');

const router = express.Router();

router.post(
  '/diagnose',
  authenticate,
  authorize(Role.customer, Role.admin),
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
  authorize(Role.worker),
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

router.post(
  '/estimate-price',
  authenticate,
  authorize(Role.customer, Role.admin),
  agentRateLimiter,
  validate(estimatePriceSchema),
  aiController.estimatePrice
);

router.post(
  '/reviews/analyze',
  authenticate,
  agentRateLimiter,
  validate(analyzeReviewsSchema),
  aiController.analyzeReviews
);

router.get(
  '/reviews/worker-summary',
  authenticate,
  authorize(Role.worker),
  validate(reviewInsightsQuerySchema, 'query'),
  aiController.getWorkerReviewSummary
);

router.get(
  '/reviews/admin-insights',
  authenticate,
  authorize(Role.admin),
  validate(reviewInsightsQuerySchema, 'query'),
  aiController.getAdminReviewInsights
);

module.exports = router;
