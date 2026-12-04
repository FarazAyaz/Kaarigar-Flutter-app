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
    .default('en-US'),
  timezoneOffsetMinutes: z
    .number()
    .int()
    .min(-720)
    .max(840)
    .optional()
    .default(300), // PKT = UTC+5 (300 minutes)
});

module.exports = {
  parseVoiceIntentSchema,
};
