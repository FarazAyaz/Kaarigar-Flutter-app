const { z } = require('zod');
const env = require('../../utils/env');
const gemini = require('../ai/geminiProvider');
const openai = require('../ai/openaiProvider');

/**
 * Optional LLM conversational polish for Voice Agent replies.
 *
 * How it works:
 * - First, our backend code runs real DB queries and builds a safe, accurate
 *   `fallbackReply`.
 * - If GEMINI_API_KEY or OPENAI_API_KEY is configured on the server, we ask
 *   the LLM to make that reply sound more natural while staying strictly
 *   grounded in `toolContext`.
 * - If no key is set (or the API times out/errors), we return `fallbackReply`
 *   immediately so the app never crashes or hangs.
 */
const llmReplySchema = z.object({
  replyText: z.string().min(4).max(480),
  quickReplies: z.array(z.string().max(40)).max(5).optional(),
});

async function tryLlmConversationalPolish({
  session,
  role,
  urdu,
  transcript,
  intent,
  toolContext,
  fallbackReply,
  quickReplies,
}) {
  const useGemini = gemini.isConfigured();
  const useOpenAi = !useGemini && openai.isConfigured();
  if (!useGemini && !useOpenAi) {
    return { replyText: fallbackReply, quickReplies, source: 'fallback' };
  }

  const systemPrompt = [
    'You are Kaarigar AI Voice Assistant for ordinary Pakistani users in Islamabad and Rawalpindi.',
    `Authenticated user role: ${role}.`,
    urdu
      ? 'Respond in simple, warm, natural everyday Pakistani Urdu (Urdu script, short sentences, polite "آپ"). Avoid technical English jargon.'
      : 'Respond in simple, warm, clear everyday English (short sentences, no technical jargon).',
    'Ask AT MOST ONE simple follow-up question if information is still missing.',
    'NEVER repeat a question for details already present in currentSlots.',
    'STRICT FACTUALITY: NEVER invent worker names, ratings, prices, availability, or booking statuses. Use ONLY facts inside toolContext.',
    'If pendingAction is present, clearly ask the user to confirm before anything is booked, cancelled, or changed.',
    'Return ONLY valid JSON: { "replyText": string, "quickReplies": string[] }',
  ].join('\n');

  const contextBlock = JSON.stringify({
    currentIntent: intent,
    currentSlots: session.slots,
    pendingAction: session.pendingAction,
    toolContext,
    suggestedFallbackReply: fallbackReply,
  });

  const userTurnText = `Latest user utterance: ${transcript}\nReal verified Kaarigar system data:\n${contextBlock}`;

  try {
    let raw = null;
    if (useGemini) {
      const contents = session.messages.slice(-8).map((m) => ({
        role: m.role === 'assistant' ? 'model' : 'user',
        parts: [{ text: m.text }],
      }));
      contents.push({ role: 'user', parts: [{ text: userTurnText }] });
      raw = await gemini.generateJson({
        systemPrompt,
        contents,
        temperature: 0.25,
      });
    } else {
      const messages = session.messages.slice(-8).map((m) => ({
        role: m.role === 'assistant' ? 'assistant' : 'user',
        content: m.text,
      }));
      messages.push({ role: 'user', content: userTurnText });
      raw = await openai.generateJson({
        systemPrompt,
        messages,
        temperature: 0.25,
      });
    }

    const parsed = llmReplySchema.safeParse(raw);
    if (parsed.success && parsed.data.replyText.trim().length > 4) {
      return {
        replyText: parsed.data.replyText.trim().slice(0, 450),
        quickReplies:
          parsed.data.quickReplies && parsed.data.quickReplies.length > 0
            ? parsed.data.quickReplies
            : quickReplies,
        source: useGemini ? 'gemini' : 'openai',
      };
    }
  } catch (err) {
    if (env.nodeEnv !== 'test') {
      // eslint-disable-next-line no-console
      console.warn('[agent.service] LLM polish failed, using deterministic reply:', err.message);
    }
  }

  return { replyText: fallbackReply, quickReplies, source: 'fallback' };
}

module.exports = {
  tryLlmConversationalPolish,
};
