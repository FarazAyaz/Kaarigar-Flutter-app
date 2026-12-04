const { z } = require('zod');

const listVerificationsQuerySchema = z.object({
  status: z
    .enum(['all', 'pending', 'approved', 'rejected'], {
      error: 'Status filter must be all, pending, approved, or rejected.',
    })
    .optional(),
});

const reviewVerificationSchema = z
  .object({
    status: z.enum(['approved', 'rejected'], {
      error: 'Status must be either "approved" or "rejected".',
    }),
    adminRemark: z
      .string()
      .trim()
      .max(500, 'Admin remark must be at most 500 characters')
      .optional()
      .default(''),
  })
  .superRefine((data, ctx) => {
    if (data.status === 'rejected' && data.adminRemark.length < 5) {
      ctx.addIssue({
        code: 'custom',
        path: ['adminRemark'],
        message: 'Please provide a clear rejection remark (at least 5 characters).',
      });
    }
  });

const resolveFlagSchema = z.object({
  action: z.enum(['remove', 'keep', 'message'], {
    error: 'Action must be remove, keep, or message.',
  }),
  remark: z.string().trim().max(500).optional().default(''),
});

module.exports = {
  listVerificationsQuerySchema,
  reviewVerificationSchema,
  resolveFlagSchema,
};
