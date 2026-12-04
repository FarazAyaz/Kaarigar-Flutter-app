const workerService = require('../services/worker.service');
const aiService = require('../services/ai/aiService');
const AppError = require('../utils/AppError');
const { sendSuccess } = require('../utils/response');

async function listWorkers(req, res) {
  const filters = req.validated?.query || {};
  const result = await workerService.listWorkers(filters);
  return sendSuccess(res, result, 200);
}

async function getWorkerById(req, res) {
  const fromArea =
    typeof req.query.fromArea === 'string' ? req.query.fromArea : undefined;
  const worker = await workerService.getWorkerById(req.params.id, { fromArea });
  return sendSuccess(res, { worker }, 200);
}

async function getWorkerReviewSummary(req, res) {
  const forceRefresh = req.query.refresh === 'true';
  const summary = await aiService.getOrRefreshWorkerReviewSummary(
    req.params.id,
    { forceRefresh }
  );
  if (!summary) {
    throw new AppError('Worker not found.', 404);
  }
  return sendSuccess(res, summary, 200);
}

async function getMyAvailability(req, res) {
  const availability = await workerService.getMyAvailability(req.user.id);
  return sendSuccess(res, availability, 200);
}

async function updateMyAvailability(req, res) {
  const availability = await workerService.setMyAvailability(
    req.user.id,
    req.body.isAvailable
  );
  return sendSuccess(res, availability, 200);
}

async function getMyProfile(req, res) {
  const profile = await workerService.getMyProfile(req.user.id);
  return sendSuccess(
    res,
    {
      profile,
      user: {
        id: req.user.id,
        name: req.user.name,
        email: req.user.email,
        phone: req.user.phone,
        role: req.user.role,
      },
    },
    200
  );
}

async function upsertMyProfile(req, res) {
  const profile = await workerService.upsertMyProfile(req.user.id, req.body);
  return sendSuccess(res, { profile }, 200);
}

async function uploadMyPhotos(req, res) {
  const files = req.files || {};
  const profileFile = Array.isArray(files.profilePhoto) ? files.profilePhoto[0] : null;
  const workFiles = Array.isArray(files.workPhotos) ? files.workPhotos : [];

  const profilePhotoUrl = profileFile
    ? `/uploads/workers/${profileFile.filename}`
    : undefined;
  const workPhotoUrls = workFiles.map((f) => `/uploads/workers/${f.filename}`);

  const profile = await workerService.updateMyPhotos(req.user.id, {
    profilePhotoUrl,
    workPhotoUrls,
  });
  return sendSuccess(res, { profile }, 200);
}

module.exports = {
  listWorkers,
  getWorkerById,
  getWorkerReviewSummary,
  getMyProfile,
  upsertMyProfile,
  uploadMyPhotos,
  getMyAvailability,
  updateMyAvailability,
};
