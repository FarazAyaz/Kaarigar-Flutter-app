const adminService = require('../services/admin.service');
const { sendSuccess } = require('../utils/response');

async function getStats(_req, res) {
  const stats = await adminService.getPlatformStats();
  return sendSuccess(res, stats, 200);
}

async function getOverview(_req, res) {
  const overview = await adminService.getAdminOverview();
  return sendSuccess(res, overview, 200);
}

async function listWorkers(req, res) {
  const status = typeof req.query.status === 'string' ? req.query.status : undefined;
  const tab = typeof req.query.tab === 'string' ? req.query.tab : undefined;
  const q = typeof req.query.q === 'string' ? req.query.q : undefined;
  const workers = await adminService.listWorkers({ status, tab, q });
  return sendSuccess(res, { workers }, 200);
}

async function suspendWorker(req, res) {
  const worker = await adminService.setWorkerSuspended(req.params.id, true);
  return sendSuccess(res, { worker }, 200);
}

async function unsuspendWorker(req, res) {
  const worker = await adminService.setWorkerSuspended(req.params.id, false);
  return sendSuccess(res, { worker }, 200);
}

async function listBookings(req, res) {
  const result = await adminService.listAdminBookings({
    status: typeof req.query.status === 'string' ? req.query.status : undefined,
    category:
      typeof req.query.category === 'string' ? req.query.category : undefined,
    q: typeof req.query.q === 'string' ? req.query.q : undefined,
    page: req.query.page ? Number(req.query.page) : 1,
  });
  return sendSuccess(res, result, 200);
}

async function listFlags(req, res) {
  const flags = await adminService.listFlags({
    status: typeof req.query.status === 'string' ? req.query.status : undefined,
    type: typeof req.query.type === 'string' ? req.query.type : undefined,
  });
  return sendSuccess(res, { flags }, 200);
}

async function resolveFlag(req, res) {
  const flag = await adminService.resolveFlag(
    req.params.id,
    req.user.id,
    req.body
  );
  return sendSuccess(res, { flag }, 200);
}

async function getTrust(_req, res) {
  const trust = await adminService.getTrustSummary();
  return sendSuccess(res, trust, 200);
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
  getOverview,
  listWorkers,
  suspendWorker,
  unsuspendWorker,
  listBookings,
  listFlags,
  resolveFlag,
  getTrust,
  listVerifications,
  getVerificationById,
  reviewVerification,
};
