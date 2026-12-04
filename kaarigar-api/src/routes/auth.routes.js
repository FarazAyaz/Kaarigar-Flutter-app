const express = require('express');
const authController = require('../controllers/auth.controller');
const validate = require('../middleware/validate');
const { authenticate } = require('../middleware/auth');
const { authRateLimiter } = require('../middleware/rateLimiter');
const { registerSchema, loginSchema } = require('../validators/auth.validator');

const router = express.Router();

router.post(
  '/register',
  authRateLimiter,
  validate(registerSchema),
  authController.register
);
router.post(
  '/login',
  authRateLimiter,
  validate(loginSchema),
  authController.login
);
router.get('/me', authenticate, authController.me);
router.post('/logout', authenticate, authController.logout);

module.exports = router;
