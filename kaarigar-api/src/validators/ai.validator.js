const { z } = require('zod');

const diagnoseSchema = z.object({
  text: z.string().trim().max(1000).optional().default(''),
  locale: z.string().trim().max(20).optional().default('en'),
});

const translateSchema = z.object({
  text: z.string().trim().min(1, 'Text is required').max(2000),
  from: z.enum(['en', 'ur', 'auto']).optional().default('auto'),
  to: z.enum(['en', 'ur']).optional().default('ur'),
});

const workerProfileFromVoiceSchema = z.object({
  transcript: z.string().trim().max(2000).optional().default(''),
  answers: z.array(z.string().trim().max(500)).max(6).optional().default([]),
});

const workerJobLineSchema = z.object({
  workerId: z.string().uuid('Valid workerId is required'),
});

module.exports = {
  diagnoseSchema,
  translateSchema,
  workerProfileFromVoiceSchema,
  workerJobLineSchema,
};
