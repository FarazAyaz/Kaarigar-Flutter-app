const { z } = require('zod');

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const PAKISTAN_PHONE_REGEX = /^(\+92|0)?3\d{9}$/;

const upsertWorkerProfileSchema = z.object({
  fullName: z
    .string()
    .trim()
    .min(2, 'Full name must be at least 2 characters')
    .max(80, 'Full name must be at most 80 characters')
    .optional(),
  phone: z
    .string()
    .trim()
    .refine(
      (val) => !val || PAKISTAN_PHONE_REGEX.test(val.replace(/[\s-]/g, '')),
      'Phone must be a valid Pakistani mobile number (e.g. +923001234567 or 03001234567)'
    )
    .transform((val) => {
      if (!val) return undefined;
      const digits = val.replace(/[\s-]/g, '');
      if (digits.startsWith('03')) return `+92${digits.slice(1)}`;
      if (digits.startsWith('3')) return `+92${digits}`;
      return digits;
    })
    .optional(),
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
  city: z
    .string()
    .trim()
    .min(2, 'City must be at least 2 characters')
    .max(60, 'City must be at most 60 characters')
    .optional(),
  area: z
    .string({ error: 'Service area is required' })
    .trim()
    .min(2, 'Area must be at least 2 characters')
    .max(80, 'Area must be at most 80 characters'),
  workingHours: z
    .string()
    .trim()
    .max(120, 'Working hours must be at most 120 characters')
    .optional(),
  bio: z
    .string()
    .trim()
    .max(600, 'Bio must be at most 600 characters')
    .optional()
    .default(''),
  experienceYears: z.coerce.number().int().min(0).max(60).optional(),
  profilePhotoUrl: z.string().trim().max(500).nullable().optional(),
  workPhotoUrls: z.array(z.string().trim().max(500)).max(6).optional(),
  languagePref: z.enum(['en', 'ur']).optional(),
});

const updateAvailabilitySchema = z.object({
  isAvailable: z.boolean({ error: 'isAvailable must be a boolean' }),
});

const listWorkersQuerySchema = z.object({
  category: z.enum(VALID_CATEGORIES).optional(),
  area: z.string().trim().max(80).optional(),
  fromArea: z.string().trim().max(80).optional(),
  q: z.string().trim().max(100).optional(),
  verified: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional(),
  availableNow: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional(),
  maxDistanceKm: z.coerce.number().min(0.5).max(100).optional(),
  minRating: z.coerce.number().min(0).max(5).optional(),
  maxRate: z.coerce.number().int().min(0).optional(),
  sort: z.enum(['distance', 'rating', 'price', 'rate', 'rate_desc']).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(10),
});

module.exports = {
  VALID_CATEGORIES,
  upsertWorkerProfileSchema,
  updateAvailabilitySchema,
  listWorkersQuerySchema,
};
