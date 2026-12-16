const { z } = require('zod');

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const diagnoseSchema = z.object({
  text: z.string().trim().max(1500).optional().default(''),
  categoryHint: z
    .enum(VALID_CATEGORIES)
    .optional()
    .or(z.literal('').transform(() => undefined)),
  answers: z
    .union([
      z.array(z.string().trim().max(500)).max(8),
      z.string().trim().max(2000),
    ])
    .optional()
    .default([]),
  locale: z.string().trim().max(20).optional().default('en'),
});

const translateSchema = z.object({
  text: z.string().trim().min(1, 'Text is required').max(2000),
  from: z.enum(['en', 'ur', 'auto']).optional().default('auto'),
  to: z.enum(['en', 'ur']).optional().default('ur'),
});

const workerProfileFromVoiceSchema = z.object({
  transcript: z.string().trim().max(2000).optional().default(''),
  answers: z
    .union([
      z.array(z.string().trim().max(500)).max(10),
      z.string().trim().max(2000),
    ])
    .optional()
    .default([]),
  locale: z.string().trim().max(20).optional().default('ur-PK'),
});

const workerJobLineSchema = z.object({
  workerId: z.string().uuid('Valid workerId is required'),
});

const estimatePriceSchema = z.object({
  category: z.enum(VALID_CATEGORIES, {
    errorMap: () => ({ message: 'Valid service category is required.' }),
  }),
  problemDescription: z.string().trim().max(1500).optional().default(''),
  diagnosisTitle: z.string().trim().max(300).optional().default(''),
  diagnosisSummary: z.string().trim().max(1000).optional().default(''),
  city: z.string().trim().max(80).optional().default(''),
  area: z.string().trim().max(120).optional().default(''),
  complexity: z
    .enum(['simple', 'standard', 'complex'])
    .optional()
    .or(z.literal('').transform(() => undefined)),
  materialsProvidedByCustomer: z.boolean().optional(),
  answers: z.array(z.string().trim().max(400)).max(8).optional().default([]),
  locale: z.string().trim().max(20).optional().default('en'),
});

module.exports = {
  diagnoseSchema,
  translateSchema,
  workerProfileFromVoiceSchema,
  workerJobLineSchema,
  estimatePriceSchema,
};
