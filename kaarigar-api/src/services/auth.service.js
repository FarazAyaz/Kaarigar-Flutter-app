const bcrypt = require('bcrypt');
const { Role } = require('@prisma/client');
const prisma = require('../utils/prisma');
const { signToken } = require('../utils/jwt');
const AppError = require('../utils/AppError');
const { USER_PUBLIC_SELECT } = require('../middleware/auth');

const SALT_ROUNDS = 12;
const ALLOWED_SIGNUP_ROLES = new Set([Role.customer, Role.worker]);

async function register({ name, email, phone, password, role }) {
  if (!ALLOWED_SIGNUP_ROLES.has(role)) {
    throw new AppError(
      'Registration is only allowed for customer or worker accounts.',
      403
    );
  }

  const normalizedEmail = email.toLowerCase().trim();
  const existingUser = await prisma.user.findUnique({
    where: { email: normalizedEmail },
    select: { id: true },
  });

  if (existingUser) {
    throw new AppError('An account with this email already exists.', 409);
  }

  const passwordHash = await bcrypt.hash(password, SALT_ROUNDS);

  const user = await prisma.user.create({
    data: {
      name,
      email: normalizedEmail,
      phone,
      passwordHash,
      role,
    },
    select: USER_PUBLIC_SELECT,
  });

  const token = signToken({
    sub: user.id,
    role: user.role,
    email: user.email,
  });

  return { user, token };
}

async function login({ email, password }) {
  const normalizedEmail = email.toLowerCase().trim();

  const userRecord = await prisma.user.findUnique({
    where: { email: normalizedEmail },
    include: {
      workerProfile: {
        select: {
          id: true,
          category: true,
          skills: true,
          rate: true,
          area: true,
          bio: true,
          isVerified: true,
        },
      },
    },
  });

  if (!userRecord) {
    throw new AppError('Invalid email or password.', 401);
  }

  const isPasswordValid = await bcrypt.compare(password, userRecord.passwordHash);
  if (!isPasswordValid) {
    throw new AppError('Invalid email or password.', 401);
  }

  const { passwordHash: _removed, ...user } = userRecord;

  const token = signToken({
    sub: user.id,
    role: user.role,
    email: user.email,
  });

  return { user, token };
}

module.exports = {
  register,
  login,
};
