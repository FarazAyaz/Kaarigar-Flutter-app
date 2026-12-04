const complaintService = require('../services/complaint.service');
const { sendSuccess } = require('../utils/response');

async function createComplaint(req, res) {
  const complaint = await complaintService.createComplaint(
    req.user.id,
    req.body
  );
  return sendSuccess(res, { complaint }, 201);
}

async function getMyComplaints(req, res) {
  const complaints = await complaintService.listCustomerComplaints(req.user.id);
  return sendSuccess(res, { complaints }, 200);
}

async function listAdminComplaints(req, res) {
  const status = req.validated?.query?.status;
  const complaints = await complaintService.listAdminComplaints({ status });
  return sendSuccess(res, { complaints }, 200);
}

async function resolveComplaint(req, res) {
  const complaint = await complaintService.resolveComplaint(
    req.params.id,
    req.body
  );
  return sendSuccess(res, { complaint }, 200);
}

module.exports = {
  createComplaint,
  getMyComplaints,
  listAdminComplaints,
  resolveComplaint,
};
