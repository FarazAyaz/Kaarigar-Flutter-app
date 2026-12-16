const agentService = require('../services/agent.service');
const { getRequestLocale } = require('../utils/i18n');
const { sendSuccess } = require('../utils/response');

async function parseVoiceTranscript(req, res) {
  const {
    transcript,
    locale,
    timezoneOffsetMinutes,
    sessionId,
    resetSession,
  } = req.validated.body;

  const result = await agentService.parseVoiceBookingIntent({
    transcript,
    locale: locale || getRequestLocale(req),
    timezoneOffsetMinutes,
    sessionId,
    resetSession,
    user: req.user,
  });

  return sendSuccess(res, result, 200);
}

async function confirmAgentAction(req, res) {
  const { sessionId, actionType, confirm, locale, payload } = req.validated.body;

  const result = await agentService.confirmPendingAction({
    sessionId,
    actionType,
    confirm,
    locale: locale || getRequestLocale(req),
    payload,
    user: req.user,
  });

  return sendSuccess(res, result, 200);
}

async function resetSession(req, res) {
  const { sessionId } = req.validated.body;
  agentService.clearUserSession(req.user.id, sessionId);
  return sendSuccess(res, { cleared: true }, 200);
}

module.exports = {
  parseVoiceTranscript,
  confirmAgentAction,
  resetSession,
};
