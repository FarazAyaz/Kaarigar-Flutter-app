const { z } = require('zod');

const createBookingSchema = z
  .object({
    workerId: z
      .string({ error: 'Worker ID is required' })
      .uuid('Invalid worker ID format'),
    description: z
      .string({ error: 'Job description is required' })
      .trim()
      .min(6, 'Please describe the job in at least 6 characters')
      .max(1000, 'Description must be at most 1000 characters'),
    address: z
      .string({ error: 'Service address is required' })
      .trim()
      .min(5, 'Please provide a complete address (at least 5 characters)')
      .max(300, 'Address must be at most 300 characters'),
    urgency: z.enum(['now', 'today', 'scheduled']).optional().default('scheduled'),
    scheduledDate: z
      .string()
      .refine((val) => !Number.isNaN(Date.parse(val)), 'Invalid date/time format')
      .transform((val) => new Date(val))
      .optional(),
    priceMin: z.coerce.number().int().min(0).max(500000).nullable().optional(),
    priceMax: z.coerce.number().int().min(0).max(500000).nullable().optional(),
    photoUrls: z.array(z.string().trim().max(500)).max(5).optional().default([]),
    voiceNoteUrl: z.string().trim().max(500).nullable().optional(),
    voiceTranscript: z.string().trim().max(1500).nullable().optional(),
    // Accept either a structured AI diagnosis object or a short summary string from Flutter
    aiDiagnosis: z
      .union([z.record(z.string(), z.any()), z.string().trim().max(1000)])
      .nullable()
      .optional(),
  })
  .superRefine((data, ctx) => {
    if (data.urgency === 'scheduled') {
      if (!data.scheduledDate) {
        ctx.addIssue({
          code: 'custom',
          path: ['scheduledDate'],
          message: 'Scheduled date and time are required',
        });
      } else if (data.scheduledDate.getTime() <= Date.now() - 2 * 60 * 1000) {
        ctx.addIssue({
          code: 'custom',
          path: ['scheduledDate'],
          message: 'Scheduled date and time must be in the future',
        });
      }
    }
    if (
      data.priceMin !== undefined &&
      data.priceMin !== null &&
      data.priceMax !== undefined &&
      data.priceMax !== null &&
      data.priceMax < data.priceMin
    ) {
      ctx.addIssue({
        code: 'custom',
        path: ['priceMax'],
        message: 'Maximum price must be greater than or equal to minimum price',
      });
    }
  });

const listBookingsQuerySchema = z.object({
  tab: z.enum(['active', 'past', 'cancelled']).optional(),
  status: z
    .enum([
      'all',
      'pending',
      'accepted',
      'on_the_way',
      'in_progress',
      'completed',
      'declined',
      'cancelled',
      'expired',
    ])
    .optional(),
  onlyPending: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional(),
});

const updateBookingStatusSchema = z.object({
  status: z
    .string({ error: 'Status is required' })
    .trim()
    .toLowerCase()
    .pipe(
      z.enum(['accepted', 'on_the_way', 'in_progress', 'declined', 'completed'], {
        error: 'Status must be accepted, on_the_way, in_progress, declined, or completed.',
      })
    ),
  declineReason: z.string().trim().max(300).optional(),
  declineReasonCode: z
    .enum(['too_far', 'busy', 'wrong_trade', 'price_low', 'other'])
    .optional(),
  etaMinutes: z.coerce.number().int().min(1).max(180).optional(),
  cashReceived: z.coerce.number().int().min(0).max(500000).optional(),
});

const declineBookingSchema = z.object({
  declineReasonCode: z
    .enum(['too_far', 'busy', 'wrong_trade', 'price_low', 'other'])
    .optional()
    .default('other'),
  declineReason: z.string().trim().max(300).optional(),
});

const onTheWaySchema = z.object({
  etaMinutes: z.coerce.number().int().min(1).max(180).optional().default(15),
});

const startBookingSchema = z.object({
  code: z
    .string({ error: '4-digit start code is required' })
    .trim()
    .regex(/^\d{4}$/, 'Start code must be a 4-digit number'),
});

const completeBookingSchema = z.object({
  cashReceived: z.coerce.number().int().min(0).max(500000).optional(),
  completionPhotoUrl: z.string().trim().max(500).optional(),
});

const cancelBookingSchema = z.object({
  reason: z.string().trim().max(300).optional(),
});

const createOfferSchema = z.object({
  amount: z.coerce
    .number({ error: 'Offer amount is required' })
    .int('Amount must be a whole number in PKR')
    .min(100, 'Minimum offer is Rs. 100')
    .max(500000, 'Offer amount is too high'),
});

const respondOfferSchema = z.object({
  action: z.enum(['accept', 'reject'], {
    error: 'Action must be accept or reject',
  }),
});

module.exports = {
  createBookingSchema,
  listBookingsQuerySchema,
  updateBookingStatusSchema,
  declineBookingSchema,
  onTheWaySchema,
  startBookingSchema,
  completeBookingSchema,
  cancelBookingSchema,
  createOfferSchema,
  respondOfferSchema,
};
