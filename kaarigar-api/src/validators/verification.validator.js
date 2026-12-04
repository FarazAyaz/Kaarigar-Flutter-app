const { z } = require('zod');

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
});

module.exports = {
  createVerificationSchema,
};
