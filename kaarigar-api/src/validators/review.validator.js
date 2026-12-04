const { z } = require('zod');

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
    .string({ error: 'Review comment is required' })
    .trim()
    .min(5, 'Please write a short review (at least 5 characters)')
    .max(1000, 'Comment must be at most 1000 characters'),
});

module.exports = {
  createReviewSchema,
};
