# Kaarigar AI Architecture (`docs/AI.md`)

All AI features run **strictly on the Node.js/Express server** (`kaarigar-api/src/services/ai/`). The Gemini API key (`GEMINI_API_KEY`) is never shipped in the Flutter app.

## Provider & Resilience Layer

| Component | File | Purpose |
|---|---|---|
| Grounded Fair Prices | `src/services/ai/fairPrice.js` | Islamabad/Rawalpindi PKR fair price table for all 6 trades; clamps LLM estimates so prices never hallucinate. |
| Gemini REST Client | `src/services/ai/geminiProvider.js` | Direct REST `fetch` to Gemini (`GEMINI_MODEL`, default `gemini-2.0-flash`) with `responseMimeType: "application/json"`, 12s timeout, 1 retry on 5xx, graceful 429 handling. |
| Deterministic Fallback | `src/services/ai/fallbackProvider.js` | Offline bilingual (EN + Roman Urdu + Urdu) rules for every AI endpoint when `GEMINI_API_KEY` is missing, rate-limited, or times out. |
| Orchestrator + Cache | `src/services/ai/aiService.js` | `AiCache` PostgreSQL caching (`sha256(feature + input)` + TTL), per-user daily quota (`AI_DAILY_QUOTA_PER_USER`, default 40), Zod output validation, and `"source": "ai" | "fallback"` tagging. |

## Endpoints

1. `POST /ai/diagnose` — Accepts text, up to 3 photos (`photos`), and optional voice (`audio`). Returns `{ issueTitle, explanation, urduBrief, confidence, category, urgencySuggestion, priceMin, priceMax, currency: "PKR", source }`.
2. `POST /ai/transcribe` — Accepts multipart `audio` and returns `{ transcript, language, source }`.
3. `POST /ai/translate` — Accepts `{ text, from, to }` and returns `{ translatedText, from, to, source }`.
4. `POST /ai/worker-profile-from-voice` — Extracts `{ name, category, experienceYears, area, rate, skills[], bioEn, bioUr }` from spoken/typed Urdu/English onboarding answers.
5. `GET /workers/:id/review-summary` — Cached on `WorkerProfile.aiReviewSummary` (refreshes every 24h or when a new review arrives).
6. `POST /ai/worker-job-line` — One-line insight generated from real completed jobs (`jobsCompleted`).
7. `POST /agent/parse` — Voice search/booking/diagnosis parser supporting all 6 trades (`electrician`, `plumber`, `ac`, `carpenter`, `mechanic`, `painter`) and `intent: "book" | "search" | "diagnose"`.
8. Automatic review analysis in `POST /reviews` — Computes 0–100 `trustScore` and inserts `ReviewFlag` entries for abusive words or suspicious review bursts.

## Configuration (`kaarigar-api/.env`)

```env
GEMINI_API_KEY=your_free_aistudio_key_here
GEMINI_MODEL=gemini-2.0-flash
AI_DAILY_QUOTA_PER_USER=40
UPLOAD_MAX_MB=5
```
