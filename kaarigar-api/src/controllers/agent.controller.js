const agentService = require('../services/agent.service');
const { sendSuccess } = require('../utils/response');

async function parseVoiceTranscript(req, res) {
  const { transcript, locale, timezoneOffsetMinutes } = req.validated.body;
  const result = await agentService.parseVoiceBookingIntent({
    transcript,
    locale,
    timezoneOffsetMinutes,
  });

  return sendSuccess(res, result, 200);
}

module.exports = {
  parseVoiceTranscript,
};
