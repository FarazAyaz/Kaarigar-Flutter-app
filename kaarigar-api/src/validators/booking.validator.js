const { z } = require('zod');

const createBookingSchema = z.object({
  workerId: z
    .string({ error: 'Worker ID is required' })
    .uuid('Invalid worker ID format'),
  description: z
    .string({ error: 'Job description is required' })
    .trim()
    .min(10, 'Please describe the job in at least 10 characters')
    .max(1000, 'Description must be at most 1000 characters'),
  address: z
    .string({ error: 'Service address is required' })
    .trim()
    .min(5, 'Please provide a complete address (at least 5 characters)')
    .max(300, 'Address must be at most 300 characters'),
  scheduledDate: z
    .string({ error: 'Scheduled date and time are required' })
    .refine((val) => !Number.isNaN(Date.parse(val)), 'Invalid date/time format')
    .transform((val) => new Date(val))
    .refine(
      (date) => date.getTime() > Date.now(),
      'Scheduled date and time must be in the future'
    ),
});

const listBookingsQuerySchema = z.object({
  status: z
    .enum(['all', 'pending', 'accepted', 'completed', 'declined'])
    .optional(),
});

const updateBookingStatusSchema = z.object({
  status: z
    .string({ error: 'Status is required' })
    .trim()
    .toLowerCase()
    .pipe(
      z.enum(['accepted', 'declined', 'completed'], {
        error: 'Status must be accepted, declined, or completed.',
      })
    ),
  declineReason: z
    .string()
    .trim()
    .max(300, 'Decline reason must be at most 300 characters')
    .optional(),
});

module.exports = {
  createBookingSchema,
  listBookingsQuerySchema,
  updateBookingStatusSchema,
};
