const express = require('express');
const { Role } = require('@prisma/client');
const agentController = require('../controllers/agent.controller');
const { authenticate, authorize } = require('../middleware/auth');
const { agentRateLimiter } = require('../middleware/rateLimiter');
const validate = require('../middleware/validate');
const { parseVoiceIntentSchema } = require('../validators/agent.validator');

const router = express.Router();

router.post(
  '/parse',
  agentRateLimiter,
  authenticate,
  authorize(Role.customer, Role.admin),
  validate(parseVoiceIntentSchema, 'body'),
  agentController.parseVoiceTranscript
);

module.exports = router;
