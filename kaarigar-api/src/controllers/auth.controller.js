const authService = require('../services/auth.service');
const { sendSuccess, sendMessage } = require('../utils/response');

async function register(req, res) {
  const result = await authService.register(req.body);
  return sendSuccess(res, result, 201);
}

async function login(req, res) {
  const result = await authService.login(req.body);
  return sendSuccess(res, result, 200);
}

async function me(req, res) {
  return sendSuccess(res, { user: req.user }, 200);
}

async function logout(_req, res) {
  return sendMessage(res, 'Logged out successfully.', 200);
}

module.exports = {
  register,
  login,
  me,
  logout,
};
