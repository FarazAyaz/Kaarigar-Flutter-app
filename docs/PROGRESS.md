# Kaarigar v3 Upgrade Progress Log

Assumptions & environment notes:
- Database: Prisma local PostgreSQL (`npx prisma dev -n kaarigar`) on `localhost:51214` (compatible with standard PostgreSQL on `5432`).
- App name remains **Kaarigar** (`AppConstants.appName`), replacing "Roshan Rozgar" across all screens.
- Design screenshots copied to ASCII names in `design/screens_ascii/`.
- AI uses Google Gemini REST API (`GEMINI_API_KEY` server-side only) with deterministic fallback (`source: "ai" | "fallback"`).

## Phase 1: Database and seed
- Added additive migration `20261205005500_v3_core_schema` extending `Category` (6 trades), `BookingStatus` (8 states), `WorkerProfile`, `Booking`, `Review`, and adding `PriceOffer`, `Message`, `ReviewFlag`, `AiCache`, and `src/utils/areaGeo.js` Haversine utility.
- Updated idempotent `prisma/seed.js` with 5 customers, 12 workers (2 per trade across all 6 trades), local PNG seed images in `uploads/seed/`, multi-aspect reviews, and 1 open `ReviewFlag`.
- Updated Flutter `ServiceCategory` (6 trades with Urdu labels & pastel tints), `BookingStatus` (8 states), `BookingUrgency`, `AppColors` (AI pink `#FDE7EF`), `StatusPill`, and `SkillsSelector`.


## Phase 2: Booking engine (API)
- Implemented full v3 booking lifecycle (`accept` with `FOR UPDATE` double-booking lock & 4-digit `startCode`, `decline` with reason codes, `on-the-way` with ETA, `start` with 5-attempt lockout, `complete` updating `jobsCompleted`/`onTimePercent`, `cancel` freeing worker) plus price offers (`/bookings/:id/offers`, `/offers/:id`) and 5s stale-request expiry timer.
- Added `GET/PATCH /workers/me/availability` with unverified/suspended/active-job guards and extended `GET /workers` with `availableNow`, `fromArea`, Haversine `distanceKm`/`etaMinutes`, and `sort=distance|rating|price`.
- Verified live API with `kaarigar-api/tests/phase2_booking_engine.test.js` (4/4 passing) and `flutter analyze` (0 issues).


## Phase 3: Chat (polling) and uploads
- Extended `multer` upload middleware for `voice/`, `photos/`, `completions/`, `workers/`, and mixed diagnosis uploads; added participant-only polling chat API (`GET/POST /bookings/:id/messages`, `PATCH .../read`, `GET /messages/threads`) with rate limiting and bilingual translation fallback.
- Added allowed Flutter packages (`record`, `audioplayers`, `permission_handler`, `url_launcher`), reusable `PollingService` (lifecycle pause + exponential backoff), `ChatProvider`, `ChatScreen` (M5/W7 with translated bubbles, voice playback, Urdu quick replies, `tel:` call), `CounterPriceSheet` (WM3), and `VoiceRecordSheet` (WM4).
- Verified `phase3_chat_uploads.test.js` (100% passing), `flutter analyze` (0 issues), and `flutter test`.


## Phase 4: AI service (server, Gemini free tier)
- Built modular server-only AI stack under `src/services/ai/` (`fairPrice.js`, `geminiProvider.js` with 12s timeout + 5xx retry + 429 fallback, `fallbackProvider.js`, and `aiService.js` with `AiCache` PostgreSQL caching & per-user daily quota).
- Exposed `/ai/diagnose`, `/ai/transcribe`, `/ai/translate`, `/ai/worker-profile-from-voice`, `/ai/worker-job-line`, `GET /workers/:id/review-summary`, upgraded `/agent/parse` to 6 trades + `intent`, and upgraded `POST /reviews` with 4 aspect ratings, voice review upload, `trustScore` updates, and automatic `ReviewFlag` creation.
- Documented architecture in `docs/AI.md` and verified `phase4_ai_service.test.js` (2/2 passing).


## Phase 5: Customer app (match M1–M8, CM2–CM8)
- Extended `BookingModel`, `BookingRepository`, `BookingProvider`, `PublicWorkerModel`, `CustomerRepository`, `CustomerProvider`, and `FeedbackRepository`/`FeedbackProvider` for v3 urgency, fair price range, 4-digit `startCode`, `etaMinutes`, `409 WORKER_BUSY` alternatives, AI diagnosis, and 4-aspect + voice reviews.
- Built `AiDiagnosisScreen` (M2/CM2 photo/voice/text diagnosis -> trade, confidence bar, PKR fair price, Urdu TTS brief, urgency pills) and upgraded `CustomerShellScreen` (M1 6-trade grid + enabled camera & notification bell, M3 Available now / Under 3 km chips + nearest sort, M8 Chat button).
- Upgraded `WorkerDetailScreen` (M4 AI review summary pink card, work photos gallery, on-time %, Call action), `BookingFormScreen` (CM3 urgency + CM6 Pick Another Worker sheet on busy), `BookingTrackerScreen` (M6 5-step polled tracker, 4-digit Start Code card, Call/Chat, CM7 cancel reason sheet), and `ReviewFormSheetContent` (M7 4 aspects + optional voice review).


## Phase 6: Worker app (match W1–W9, WM1–WM6, Urdu-first RTL)
- Extended `WorkerProfileModel`, `WorkerRepository`, and `WorkerProvider` with `isAvailable`, `experienceYears`, `jobsCompleted`, `onTimePercent`, `trustScore`, `uploadPhotos` (`/workers/me/photos`), `toggleAvailability` (`/workers/me/availability`), and `extractProfileFromVoice` (`/ai/worker-profile-from-voice`).
- Built `WorkerVoiceOnboardingScreen` (W3–W5 voice intro -> AI extraction -> confirm/edit -> profile & work photos), `WorkerActiveJobScreen` (W8/WM5 auto-Busy banner, Call/Chat, ETA "On the way", 4-digit Start Code verification, cash stepper + completion photo), and `IncomingCallAlertSheet` (WM1 45s countdown + bundled `assets/audio/ring.wav` chime + Urdu/English TTS read-out).
- Upgraded `WorkerShellScreen` (W6 Available/Busy Navy switch, active job banner, earnings tile, 4s polling for WM1 alerts, WM6 decline reason codes) and `WorkerJobDoneScreen` (W9 "Go available again" CTA); verified `flutter analyze` (0 issues) and 31/31 tests.


## Phase 7: Responsive Admin (A1–A5 inside Flutter app)
- Added admin-only backend routes (`GET /admin/overview`, `/admin/workers?tab=&q=`, `PATCH /admin/workers/:id/suspend|unsuspend`, `GET /admin/bookings`, `GET/PATCH /admin/flags`, `GET /admin/trust`) with 403 guards for non-admins.
- Upgraded `AdminShellScreen` to responsive `NavigationRail` (>= 900px dark navy sidebar) + `NavigationBar` (mobile), added `WeeklyTradeChart` (`CustomPainter`), Live Worker Status bars + `0 double-bookings` check, `AdminWorkersDirectorySection` (A2), `AdminBookingsTab` (A3), and `AdminFlagsTab` (A4 with Remove/Keep/Message).
- Verified `phase7_admin_console.test.js` (100% passing), `flutter analyze` (0 issues), and `flutter test` (31/31 passing).


## Phase 8: Voice, language & accessibility sweep
- Persisted EN/Urdu choice in `SecureStorageService` (`LocaleProvider.loadSavedLanguage()`) and added Noto Nastaliq Urdu typography (`AppTypography.textTheme(isUrdu: true)` with `height: 1.88`) so Urdu RTL glyphs never clip at `1.3x` text scale.
- Added `PermissionHelper` (friendly Urdu/English runtime explanation sheets via `permission_handler`) and extended `VoiceBookingIntent` with `intent: book | search | diagnose` across all 6 trades.
- Added `test/v3_widgets_and_a11y_test.dart` covering `CounterPriceSheet` (360×640 Urdu RTL at 1.3x scale), `ChatBubble`, `WeeklyTradeChart`, and `LocaleProvider`; verified `flutter analyze` (0 issues) and 35/35 Flutter tests.


## Phase 9: Security, tests, docs, final check
- Completed security audit: added root `.gitignore` (`.env`, `kaarigar-api/uploads/*`), updated `.env.example` (`GEMINI_API_KEY`, `GEMINI_MODEL`, `AI_DAILY_QUOTA_PER_USER`, `UPLOAD_MAX_MB`), verified zero `passwordHash` leaks and zero client-side API keys via `tests/phase9_security_e2e.test.js`.
- Wrote `docs/DESIGN_DIFF.md` (full `M1`–`M8`, `CM1`–`CM8`, `W1`–`W9`, `WM1`–`WM6`, `A1`–`A5` mapping), refreshed `README.md`, `docs/DEMO_SCRIPT.md`, and `docs/TEST_CASES.md`.
- Final verification green: **9/9** backend API & security tests passed, **`flutter analyze` = 0 issues**, **35/35** Flutter unit & widget tests passed.

### Final Run Commands
- **DB:** `cd kaarigar-api && npm run db:local`
- **API:** `cd kaarigar-api && npx prisma migrate deploy && npm run db:seed && npm run dev`
- **Flutter (Android Emulator — auto `http://10.0.2.2:5000`):** `cd kaarigar-app && flutter run`
- **Flutter (Chrome Web — `http://localhost:5000`, responsive Admin at `>=900px`):** `cd kaarigar-app && flutter run -d chrome`

### Known Gaps / Hardware Notes
- No local Android SDK/AVD is installed in this Windows workspace, so Android runtime verification was performed via Flutter widget tests, static analysis, and live PostgreSQL + Express API integration tests; run `flutter run` on an Android device/emulator to test hardware camera OCR, mic recording, and `tel:` dialer intents on-device.
- If `GEMINI_API_KEY` is left blank in `kaarigar-api/.env`, all AI endpoints automatically operate in deterministic bilingual fallback mode (`source: "fallback"`).
