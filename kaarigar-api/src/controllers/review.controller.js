const reviewService = require('../services/review.service');
const { sendSuccess } = require('../utils/response');

async function createReview(req, res) {
  const review = await reviewService.createReview(req.user.id, {
    ...req.body,
    voiceFile: req.file || null,
  });
  return sendSuccess(res, { review }, 201);
}

async function getMyWorkerReviews(req, res) {
  const summary = await reviewService.getWorkerReceivedReviews(req.user.id);
  return sendSuccess(res, summary, 200);
}

module.exports = {
  createReview,
  getMyWorkerReviews,
};
