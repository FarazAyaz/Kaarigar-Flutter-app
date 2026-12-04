const { z } = require('zod');

const optionalAspectScore = z.coerce.number().int().min(1).max(5).optional();

const createReviewSchema = z.object({
  bookingId: z
    .string({ error: 'Booking ID is required' })
    .uuid('Invalid booking ID format'),
  rating: z.coerce
    .number({ error: 'Rating is required' })
    .int('Rating must be a whole number between 1 and 5')
    .min(1, 'Rating must be at least 1 star')
    .max(5, 'Rating cannot exceed 5 stars'),
  comment: z
    .string()
    .trim()
    .min(5, 'Please write a short review (at least 5 characters)')
    .max(1000, 'Comment must be at most 1000 characters'),
  qualityRating: optionalAspectScore,
  punctualityRating: optionalAspectScore,
  priceRating: optionalAspectScore,
  behaviourRating: optionalAspectScore,
  tags: z
    .union([
      z.array(z.string().trim().min(1).max(40)).max(6),
      z.string().transform((s) => {
        try {
          const parsed = JSON.parse(s);
          return Array.isArray(parsed) ? parsed.map(String) : [];
        } catch (_) {
          return s
            .split(',')
            .map((v) => v.trim())
            .filter(Boolean);
        }
      }),
    ])
    .optional()
    .default([]),
});

module.exports = {
  createReviewSchema,
};
