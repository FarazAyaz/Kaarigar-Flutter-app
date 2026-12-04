const { z } = require('zod');

const PAKISTAN_PHONE_REGEX = /^(\+92|0)?3\d{9}$/;

const registerSchema = z.object({
  name: z
    .string({ error: 'Name is required' })
    .trim()
    .min(2, 'Name must be at least 2 characters')
    .max(100, 'Name must be at most 100 characters'),
  email: z
    .string({ error: 'Email is required' })
    .trim()
    .toLowerCase()
    .email('Please provide a valid email address'),
  phone: z
    .string({ error: 'Phone number is required' })
    .trim()
    .refine(
      (val) => PAKISTAN_PHONE_REGEX.test(val.replace(/[\s-]/g, '')),
      'Phone must be a valid Pakistani mobile number (e.g. +923001234567 or 03001234567)'
    )
    .transform((val) => {
      const digits = val.replace(/[\s-]/g, '');
      if (digits.startsWith('03')) {
        return `+92${digits.slice(1)}`;
      }
      if (digits.startsWith('3')) {
        return `+92${digits}`;
      }
      return digits;
    }),
  password: z
    .string({ error: 'Password is required' })
    .min(8, 'Password must be at least 8 characters')
    .max(72, 'Password must be at most 72 characters')
    .regex(/[A-Za-z]/, 'Password must contain at least one letter')
    .regex(/\d/, 'Password must contain at least one number'),
  role: z
    .enum(['customer', 'worker'], {
      error: 'Role must be either "customer" or "worker". Admin registration is not allowed.',
    })
    .default('customer'),
});

const loginSchema = z.object({
  email: z
    .string({ error: 'Email is required' })
    .trim()
    .toLowerCase()
    .email('Please provide a valid email address'),
  password: z
    .string({ error: 'Password is required' })
    .min(1, 'Password is required'),
});

module.exports = {
  registerSchema,
  loginSchema,
};
