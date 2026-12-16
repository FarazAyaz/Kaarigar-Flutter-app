const crypto = require('node:crypto');

/**
 * In-memory conversation store for the Voice Agent.
 *
 * Why a Map keyed by `${userId}:${sessionId}`?
 * - Each logged-in user can only ever read/write their own conversation.
 * - Sessions automatically expire after 30 minutes of inactivity so memory
 *   never grows without bound.
 */
const SESSION_TTL_MS = 30 * 60 * 1000;
const MAX_SESSIONS = 500;
const MAX_HISTORY_MESSAGES = 20;

const sessionStore = new Map();

function pruneSessions() {
  const now = Date.now();
  for (const [key, sess] of sessionStore.entries()) {
    if (now - sess.updatedAt > SESSION_TTL_MS) {
      sessionStore.delete(key);
    }
  }
  while (sessionStore.size > MAX_SESSIONS) {
    const oldestKey = sessionStore.keys().next().value;
    if (!oldestKey) break;
    sessionStore.delete(oldestKey);
  }
}

function createEmptySession(sessionId, userId) {
  return {
    sessionId,
    userId,
    messages: [],
    // Remembered booking details across multiple voice turns so we never re-ask
    slots: {
      category: null,
      problemDetail: null,
      city: null,
      area: null,
      address: null,
      date: null,
      urgency: null,
      complexity: null,
      workerId: null,
      workerName: null,
      lastDiagnosis: null,
      lastPriceEstimate: null,
      needsClarification: null, // e.g. 'home_mechanic_type' | 'ac_symptom' | 'price_scope'
    },
    // Set when an action needs explicit user confirmation (book / cancel / availability)
    pendingAction: null,
    updatedAt: Date.now(),
  };
}

function getOrCreateSession(userId, providedSessionId, resetSession = false) {
  pruneSessions();
  const safeUser = userId || 'anon';
  const sessionId =
    providedSessionId && providedSessionId.trim().length >= 4
      ? providedSessionId.trim()
      : `sess_${crypto.randomBytes(6).toString('hex')}`;
  const key = `${safeUser}:${sessionId}`;

  if (resetSession || !sessionStore.has(key)) {
    const fresh = createEmptySession(sessionId, safeUser);
    sessionStore.set(key, fresh);
    return fresh;
  }

  const existing = sessionStore.get(key);
  existing.updatedAt = Date.now();
  return existing;
}

function clearUserSession(userId, sessionId) {
  if (!userId) return;
  if (sessionId) {
    sessionStore.delete(`${userId}:${sessionId}`);
    return;
  }
  for (const key of sessionStore.keys()) {
    if (key.startsWith(`${userId}:`)) {
      sessionStore.delete(key);
    }
  }
}

function appendMessage(session, role, text) {
  if (!text || !text.trim()) return;
  session.messages.push({
    role,
    text: text.trim().slice(0, 600),
    timestamp: new Date().toISOString(),
  });
  if (session.messages.length > MAX_HISTORY_MESSAGES) {
    session.messages = session.messages.slice(-MAX_HISTORY_MESSAGES);
  }
}

module.exports = {
  getOrCreateSession,
  clearUserSession,
  appendMessage,
};
