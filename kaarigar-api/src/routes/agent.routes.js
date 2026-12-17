const express = require('express');
const { Role } = require('@prisma/client');
const agentController = require('../controllers/agent.controller');
const { authenticate, authorize } = require('../middleware/auth');
const { agentRateLimiter } = require('../middleware/rateLimiter');
const validate = require('../middleware/validate');
const {
  parseVoiceIntentSchema,
  confirmAgentActionSchema,
  resetAgentSessionSchema,
  guestBuddySchema,
} = require('../validators/agent.validator');

const router = express.Router();

// Public text-based Guest Assistant ("Kaarigar Buddy") — zero private data access
router.post(
  '/guest',
  agentRateLimiter,
  validate(guestBuddySchema, 'body'),
  agentController.guestBuddyChat
);

// Multi-turn conversational voice agent (role-scoped tools enforced inside agent.service.js)
router.post(
  '/parse',
  agentRateLimiter,
  authenticate,
  authorize(Role.customer, Role.worker, Role.admin),
  validate(parseVoiceIntentSchema, 'body'),
  agentController.parseVoiceTranscript
);

// Explicit confirmation endpoint for mutating actions (booking create/cancel, worker availability)
router.post(
  '/confirm',
  agentRateLimiter,
  authenticate,
  authorize(Role.customer, Role.worker, Role.admin),
  validate(confirmAgentActionSchema, 'body'),
  agentController.confirmAgentAction
);

// Clear active conversational session for authenticated user
router.post(
  '/reset',
  agentRateLimiter,
  authenticate,
  authorize(Role.customer, Role.worker, Role.admin),
  validate(resetAgentSessionSchema, 'body'),
  agentController.resetSession
);

module.exports = router;
