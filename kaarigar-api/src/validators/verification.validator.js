const { z } = require('zod');

const cnicExtractedFieldsSchema = z.object({
  fullName: z.string().trim().max(100).nullable().optional(),
  fatherOrHusbandName: z.string().trim().max(100).nullable().optional(),
  cnicNumber: z
    .string()
    .trim()
    .regex(/^\d{5}-\d{7}-\d$/, 'CNIC number must follow 5-7-1 format (e.g. 61101-1234567-1)')
    .nullable()
    .optional(),
  dateOfBirth: z.string().trim().max(30).nullable().optional(),
  issueDate: z.string().trim().max(30).nullable().optional(),
  expiryDate: z.string().trim().max(30).nullable().optional(),
  ocrEngine: z.string().trim().max(40).nullable().optional(),
  confidence: z.coerce.number().min(0).max(1).nullable().optional(),
});

const createVerificationSchema = z.object({
  identityDetails: z
    .string({ error: 'Identity details (e.g. CNIC number) are required' })
    .trim()
    .min(5, 'Identity details must be at least 5 characters')
    .max(300, 'Identity details must be at most 300 characters'),
  extractedText: z
    .string()
    .transform((s) => s.replace(/\r\n/g, '\n').trim())
    .pipe(z.string().max(4000, 'Extracted OCR text must be at most 4000 characters'))
    .optional(),
  extractedFields: z
    .union([
      cnicExtractedFieldsSchema,
      z.string().transform((raw, ctx) => {
        if (!raw.trim()) return undefined;
        try {
          const parsed = JSON.parse(raw);
          const validated = cnicExtractedFieldsSchema.safeParse(parsed);
          if (!validated.success) {
            ctx.addIssue({
              code: 'custom',
              message: validated.error.issues[0]?.message || 'Invalid extractedFields JSON',
            });
            return z.NEVER;
          }
          return validated.data;
        } catch (_) {
          ctx.addIssue({
            code: 'custom',
            message: 'extractedFields must be valid JSON.',
          });
          return z.NEVER;
        }
      }),
    ])
    .optional(),
  skillDetails: z
    .string({ error: 'Skill and experience details are required' })
    .trim()
    .min(10, 'Please describe your trade skills and experience (at least 10 characters)')
    .max(1000, 'Skill details must be at most 1000 characters'),
  documentUrl: z
    .string()
    .trim()
    .max(500, 'Document URL is too long')
    .optional(),
  backDocumentUrl: z
    .string()
    .trim()
    .max(500, 'Back document URL is too long')
    .optional(),
});

module.exports = {
  createVerificationSchema,
  cnicExtractedFieldsSchema,
};
