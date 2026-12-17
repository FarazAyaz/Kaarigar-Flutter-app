const { z } = require('zod');

const parseVoiceIntentSchema = z.object({
  transcript: z
    .string({ error: 'Voice transcript is required' })
    .trim()
    .min(2, 'Please speak a little more clearly (transcript is too short).')
    .max(600, 'Voice transcript must be at most 600 characters.'),
  locale: z
    .string()
    .trim()
    .max(20)
    .optional()
    .default('ur-PK'),
  timezoneOffsetMinutes: z
    .number()
    .int()
    .min(-720)
    .max(840)
    .optional()
    .default(300), // PKT = UTC+5 (300 minutes)
  sessionId: z.string().trim().min(4).max(80).optional(),
  resetSession: z.boolean().optional().default(false),
});

const confirmAgentActionSchema = z.object({
  sessionId: z.string().trim().min(4).max(80),
  actionType: z.enum([
    'create_booking',
    'cancel_booking',
    'update_availability',
  ]),
  confirm: z.boolean(),
  locale: z.string().trim().max(20).optional().default('ur-PK'),
  payload: z.record(z.string(), z.unknown()).optional(),
});

const resetAgentSessionSchema = z.object({
  sessionId: z.string().trim().min(4).max(80).optional(),
});

const guestBuddySchema = z.object({
  message: z
    .string({ error: 'Message is required' })
    .trim()
    .min(1, 'Please type a message.')
    .max(400, 'Message must be at most 400 characters.'),
  locale: z.string().trim().max(20).optional().default('en'),
});

module.exports = {
  parseVoiceIntentSchema,
  confirmAgentActionSchema,
  resetAgentSessionSchema,
  guestBuddySchema,
};
