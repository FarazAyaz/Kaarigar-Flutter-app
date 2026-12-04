const { z } = require('zod');

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const upsertWorkerProfileSchema = z.object({
  category: z.enum(VALID_CATEGORIES, {
    error:
      'Category must be electrician, plumber, ac, carpenter, mechanic, or painter.',
  }),
  skills: z
    .array(
      z
        .string()
        .trim()
        .min(2, 'Each skill must be at least 2 characters')
        .max(50, 'Each skill must be at most 50 characters')
    )
    .min(1, 'Please add at least one skill')
    .max(12, 'You can list at most 12 skills')
    .transform((items) => {
      const seen = new Set();
      return items.filter((item) => {
        const key = item.toLowerCase();
        if (seen.has(key)) return false;
        seen.add(key);
        return true;
      });
    }),
  rate: z.coerce
    .number({ error: 'Rate must be a valid number in PKR' })
    .int('Rate must be a whole number in PKR')
    .min(200, 'Minimum starting rate is Rs. 200')
    .max(100000, 'Maximum starting rate is Rs. 100,000'),
  area: z
    .string({ error: 'Service area is required' })
    .trim()
    .min(2, 'Area must be at least 2 characters')
    .max(80, 'Area must be at most 80 characters'),
  bio: z
    .string()
    .trim()
    .max(600, 'Bio must be at most 600 characters')
    .optional()
    .default(''),
});

const listWorkersQuerySchema = z.object({
  category: z.enum(VALID_CATEGORIES).optional(),
  area: z.string().trim().max(80).optional(),
  q: z.string().trim().max(100).optional(),
  verified: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional(),
  minRating: z.coerce.number().min(0).max(5).optional(),
  maxRate: z.coerce.number().int().min(0).optional(),
  sort: z.enum(['rating', 'rate', 'rate_desc']).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(10),
});

module.exports = {
  upsertWorkerProfileSchema,
  listWorkersQuerySchema,
};
