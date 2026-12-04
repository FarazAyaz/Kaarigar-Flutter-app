const chatService = require('../services/chat.service');
const { sendSuccess } = require('../utils/response');

async function sendMessage(req, res) {
  const body = req.body?.body;
  const mediaDurationSec = req.body?.mediaDurationSec || req.body?.durationSec;
  const message = await chatService.sendMessage(req.user, req.params.id, {
    body,
    file: req.file,
    mediaDurationSec,
  });
  return sendSuccess(res, { message }, 201);
}

async function listMessages(req, res) {
  const after = req.validated?.query?.after || req.query?.after;
  const result = await chatService.listMessages(req.user, req.params.id, { after });
  return sendSuccess(res, result, 200);
}

async function markRead(req, res) {
  const result = await chatService.markMessagesRead(req.user, req.params.id);
  return sendSuccess(res, result, 200);
}

async function listThreads(req, res) {
  const threads = await chatService.listUserThreads(req.user);
  return sendSuccess(res, { threads }, 200);
}

module.exports = {
  sendMessage,
  listMessages,
  markRead,
  listThreads,
};
