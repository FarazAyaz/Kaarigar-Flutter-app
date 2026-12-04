const adminService = require('../services/admin.service');
const { sendSuccess } = require('../utils/response');

async function getStats(_req, res) {
  const stats = await adminService.getPlatformStats();
  return sendSuccess(res, stats, 200);
}

async function listWorkers(req, res) {
  const status = typeof req.query.status === 'string' ? req.query.status : undefined;
  const workers = await adminService.listWorkers({ status });
  return sendSuccess(res, { workers }, 200);
}

async function listVerifications(req, res) {
  const status = req.validated?.query?.status;
  const verifications = await adminService.listVerifications({ status });
  return sendSuccess(res, { verifications }, 200);
}

async function getVerificationById(req, res) {
  const verification = await adminService.getVerificationById(req.params.id);
  return sendSuccess(res, { verification }, 200);
}

async function reviewVerification(req, res) {
  const verification = await adminService.reviewVerification(
    req.params.id,
    req.body
  );
  return sendSuccess(res, { verification }, 200);
}

module.exports = {
  getStats,
  listWorkers,
  listVerifications,
  getVerificationById,
  reviewVerification,
};
