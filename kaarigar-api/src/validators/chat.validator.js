const { z } = require('zod');

const listMessagesQuerySchema = z.object({
  after: z.string().datetime({ offset: true }).optional().or(z.string().min(10).optional()),
});

const sendMessageSchema = z.object({
  body: z.string().trim().max(2000).optional(),
  durationSec: z.coerce.number().int().min(1).max(300).optional(),
  mediaDurationSec: z.coerce.number().int().min(1).max(300).optional(),
  sourceLang: z.enum(['en', 'ur', 'auto']).optional().default('auto'),
});

module.exports = {
  listMessagesQuerySchema,
  sendMessageSchema,
};
