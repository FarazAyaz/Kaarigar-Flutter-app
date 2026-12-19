const prisma = require('../utils/prisma');
const { verifyToken } = require('../utils/jwt');
const AppError = require('../utils/AppError');

const USER_PUBLIC_SELECT = {
  id: true,
  name: true,
  email: true,
  phone: true,
  role: true,
  createdAt: true,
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
};

async function authenticate(req, _res, next) {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return next(new AppError('Authentication required. Please provide a Bearer token.', 401));
    }

    const token = authHeader.slice(7).trim();
    if (!token) {
      return next(new AppError('Authentication required. Please provide a Bearer token.', 401));
    }

    let decoded;
    try {
      decoded = verifyToken(token);
    } catch (err) {
      if (err.name === 'TokenExpiredError') {
        return next(new AppError('Token expired. Please log in again.', 401));
      }
      return next(new AppError('Invalid authentication token.', 401));
    }

    const user = await prisma.user.findUnique({
      where: { id: decoded.sub },
      select: USER_PUBLIC_SELECT,
    });

    if (!user) {
      return next(new AppError('Authenticated user no longer exists.', 401));
    }

    if (
      (decoded.role && decoded.role !== user.role) ||
      (decoded.email && decoded.email.toLowerCase() !== user.email.toLowerCase())
    ) {
      return next(new AppError('Authentication token does not match account.', 401));
    }

    req.user = user;
    return next();
  } catch (err) {
    return next(err);
  }
}

function authorize(...roles) {
  return (req, _res, next) => {
    if (!req.user) {
      return next(new AppError('Authentication required.', 401));
    }

    if (!roles.includes(req.user.role)) {
      return next(
        new AppError(
          `Access denied. Allowed role(s): ${roles.join(', ')}.`,
          403
        )
      );
    }

    return next();
  };
}

module.exports = {
  authenticate,
  authorize,
  USER_PUBLIC_SELECT,
};
