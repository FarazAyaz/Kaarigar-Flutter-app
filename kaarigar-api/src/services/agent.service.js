const { Role } = require('@prisma/client');
const {
  getOrCreateSession,
  clearUserSession,
  appendMessage,
} = require('./agent/sessionStore');
const {
  shouldRespondInUrdu,
  normalizeDate,
  isAffirmative,
  isNegative,
  classifyIntent,
  fallbackParseTranscript,
} = require('./agent/textParser');
const { tryLlmConversationalPolish } = require('./agent/llmPolish');
const { handleWorkerTurn } = require('./agent/workerFlows');
const { handleCustomerTurn } = require('./agent/customerFlows');
const { confirmPendingAction } = require('./agent/actionExecutor');

/**
 * Kaarigar Voice Agent Orchestrator (POST /agent/parse, /confirm, /reset).
 *
 * Each turn follows 4 simple steps:
 * 1. Load the user's session memory and record what they said.
 * 2. If they said "Yes"/"No" to a pending confirmation, run actionExecutor.
 * 3. Route to either workerFlows (for workers) or customerFlows (for customers).
 * 4. Optionally polish the reply with Gemini/OpenAI (grounded in real DB data).
 */
async function parseVoiceBookingIntent({
  transcript,
  locale = 'ur-PK',
  timezoneOffsetMinutes = 300,
  sessionId,
  resetSession = false,
  user = null,
}) {
  const cleanText = (transcript || '').trim();
  const role = user?.role || Role.customer;
  const userId = user?.id || null;
  const urdu = shouldRespondInUrdu(locale, cleanText);

  const session = getOrCreateSession(userId, sessionId, resetSession);
  appendMessage(session, 'user', cleanText);

  // Voice shortcut: user says "Haan" / "Yes" / "Nahi" / "No" to a pending action
  if (session.pendingAction && (isAffirmative(cleanText) || isNegative(cleanText))) {
    const confirmedResult = await confirmPendingAction({
      sessionId: session.sessionId,
      actionType: session.pendingAction.type,
      confirm: isAffirmative(cleanText),
      locale,
      user,
    });
    return {
      ...confirmedResult,
      transcript: cleanText,
      locale,
    };
  }

  const intent = classifyIntent(cleanText, { role, session });

  // Run role-isolated flow (worker vs customer)
  const flow =
    role === Role.worker
      ? await handleWorkerTurn({ intent, userId, cleanText, urdu, session })
      : await handleCustomerTurn({
          intent,
          userId,
          role,
          cleanText,
          timezoneOffsetMinutes,
          urdu,
          session,
        });

  const workers = flow.workers || [];
  const bookings = flow.bookings || [];
  const diagnosis = flow.diagnosis || null;
  const priceEstimate = flow.priceEstimate || null;
  const workerProfileSummary = flow.workerProfileSummary || null;
  const uiAction = flow.uiAction || null;
  const quickReplies = flow.quickReplies || [];
  const needsFollowUp = Boolean(flow.needsFollowUp);
  const toolUsed = flow.toolUsed || null;
  const confidence = flow.confidence ?? 0.85;
  const fallbackReply = flow.fallbackReply || '';

  const toolContext =
    role === Role.worker
      ? {
          bookings,
          workerProfileSummary,
          pendingAction: session.pendingAction,
        }
      : {
          workers,
          bookings,
          diagnosis: diagnosis
            ? {
                issueTitle: diagnosis.issueTitle,
                category: diagnosis.category,
                possibleCausesEn: diagnosis.possibleCausesEn,
                isDangerous: diagnosis.safetyAlert?.isDangerous || false,
              }
            : null,
          priceEstimate: priceEstimate
            ? {
                canEstimate: priceEstimate.canEstimate,
                expectedRangeLabel: priceEstimate.expectedRangeLabel,
                confidenceLevel: priceEstimate.confidenceLevel,
              }
            : null,
          uiAction,
          pendingAction: session.pendingAction,
        };

  const polished = await tryLlmConversationalPolish({
    session,
    role,
    urdu,
    transcript: cleanText,
    intent,
    toolContext,
    fallbackReply,
    quickReplies,
  });

  appendMessage(session, 'assistant', polished.replyText);

  if (role === Role.worker) {
    return {
      sessionId: session.sessionId,
      role,
      category: null,
      area: null,
      date: null,
      description: cleanText,
      intent,
      confidence,
      lowConfidence: false,
      needsFollowUp,
      replyText: polished.replyText,
      quickReplies: polished.quickReplies,
      workers: [],
      bookings,
      workerProfileSummary,
      pendingAction: session.pendingAction,
      uiAction,
      messages: session.messages,
      toolUsed,
      transcript: cleanText,
      locale,
      source: polished.source,
    };
  }

  return {
    // Legacy-compatible fields
    category: session.slots.category,
    city: session.slots.city,
    area: session.slots.area,
    date: normalizeDate(session.slots.date),
    description: session.slots.problemDetail || cleanText.slice(0, 500),
    intent,
    confidence,
    lowConfidence: confidence < 0.65 && !toolUsed,
    replyText: polished.replyText,
    transcript: cleanText,
    locale,
    source: polished.source,
    // Multi-turn conversational & action fields
    sessionId: session.sessionId,
    role,
    needsFollowUp,
    quickReplies: polished.quickReplies,
    workers,
    bookings,
    diagnosis,
    priceEstimate,
    pendingAction: session.pendingAction,
    uiAction,
    messages: session.messages,
    toolUsed,
  };
}

module.exports = {
  parseVoiceBookingIntent,
  confirmPendingAction,
  clearUserSession,
  fallbackParseTranscript,
};
