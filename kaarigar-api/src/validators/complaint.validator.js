const { z } = require('zod');

const createComplaintSchema = z.object({
  workerId: z
    .string({ error: 'Worker ID is required' })
    .uuid('Invalid worker ID format'),
  description: z
    .string({ error: 'Complaint description is required' })
    .trim()
    .min(10, 'Please describe the issue in at least 10 characters')
    .max(1000, 'Description must be at most 1000 characters'),
});

const listComplaintsQuerySchema = z.object({
  status: z
    .enum(['all', 'open', 'in_review', 'resolved', 'dismissed'], {
      error: 'Status filter must be all, open, in_review, resolved, or dismissed.',
    })
    .optional(),
});

const resolveComplaintSchema = z.object({
  status: z
    .string({ error: 'Status is required' })
    .trim()
    .toLowerCase()
    .pipe(
      z.enum(['resolved', 'dismissed'], {
        error: 'Status must be either "resolved" or "dismissed".',
      })
    ),
  adminRemark: z
    .string({ error: 'Admin remark is required' })
    .trim()
    .min(5, 'Please provide a clear resolution remark (at least 5 characters)')
    .max(500, 'Admin remark must be at most 500 characters'),
});

module.exports = {
  createComplaintSchema,
  listComplaintsQuerySchema,
  resolveComplaintSchema,
};
