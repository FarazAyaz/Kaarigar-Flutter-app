# Kaarigar v3 — Design-to-Implementation Mapping (`DESIGN_DIFF.md`)

Every screen from `design/screens_ascii/` mapped to the shipped Kaarigar v3 codebase (app name **Kaarigar**, replacing "Roshan Rozgar" everywhere, strictly adhering to the proposal tech lock).

## Customer Screens (`M1`–`M8`, `CM1`–`CM8`)

| Screen | Status | Implementation & Notes |
|---|---|---|
| **M1 — Home** | **Matched** | `CustomerShellScreen` Home tab: Deep Navy hero, Area chip picker, EN/اردو toggle, Notification bell with unread badge, Search bar with enabled Mic (voice agent) & Camera (AI diagnosis), 6 trade tiles (`Electrician`, `Plumber`, `AC`, `Carpenter`, `Mechanic`, `Painter`), "Available near you" verified workers. |
| **M2 — AI Diagnosis** | **Matched** | `AiDiagnosisScreen` (`POST /ai/diagnose`): text + up to 3 photos + voice note -> AI-pink diagnosis card, confidence progress bar, trade badge, grounded PKR fair price range, Urdu worker brief with TTS Listen button, Urgency pills (`Right now`, `Today`, `Pick time`), "See available workers" CTA. |
| **M3 — Search Results** | **Adapted** | `CustomerShellScreen` Search tab: Area chips, `Available now`, `Under 3 km`, `4+ ★`, `Verified only`, category chips, Nearest/Best/Lowest sort, pagination & shimmer. **No live GPS map SDK** (proposal puts maps out of scope; uses deterministic Haversine area-center distance in km & ETA). |
| **M4 — Worker Profile** | **Matched** | `WorkerDetailScreen`: Centered trust card, Verified shield, `Rating | Jobs done | On-time %` row, AI-pink `"What neighbours say — AI summary"` (`GET /workers/:id/review-summary`), horizontal **Work Photos** gallery, skills/bio, verified reviews, `tel:` Call + sticky Request bar. |
| **M5 — Chat** | **Matched** | `ChatScreen` (HTTP polling every 3s via `PollingService`, no Socket.IO): original + translated bubbles, voice note playback (`audioplayers`) + recording (`WM4`), fair-price bar, actionable price offer cards (`Accept` / `Counter`), `tel:` Call. |
| **M6 — Live Tracking** | **Adapted** | `BookingTrackerScreen`: 5-step polled stepper (`Requested → Accepted → On way → Working → Done`), ETA pill, big **4-digit Start Code** card, `Call` + `Chat`, `CM7` cancel sheet. Live GPS map omitted per proposal scope. |
| **M7 — Leave Review** | **Matched** | `ReviewFormSheetContent`: Overall 5-star rating, 4 aspect ratings (`Quality`, `On time`, `Fair price`, `Behaviour`), quick tags, optional voice review recording (`POST /reviews` multipart), comment. |
| **M8 — My Bookings** | **Matched** | `CustomerShellScreen` Bookings tab: `Active / Completed / Cancelled` tabs, pastel trade icons, status pills, `Chat`, `Track`, `Leave Review`, `Book again`. |
| **CM1 — OTP Login Modal** | **Skipped** | Replaced by Email + Password + JWT (`LoginScreen` / `RegisterScreen`) per proposal Section 9 tech lock (no SMS/OTP gateway). |
| **CM2 — Analysing Photo** | **Matched** | Embedded animated AI-pink analysing state inside `AiDiagnosisScreen`. |
| **CM3 — Confirm Request** | **Matched** | `BookingFormScreen`: Urgency pills, AI fair price estimate banner, Voice/AI draft pre-fill, date/time picker. |
| **CM4 — Counter Offer** | **Matched** | `CounterPriceSheet` (`WM3`) + offer cards inside `ChatScreen`. |
| **CM5 — Booking Confirmed** | **Matched** | `BookingConfirmationScreen` -> links directly to `M6` Tracker. |
| **CM6 — Worker Busy / Pick Another** | **Matched** | Automatic bottom sheet in `BookingFormScreen` triggered on `409 WORKER_BUSY` showing available `alternatives[]` from the server. |
| **CM7 — Cancel Booking** | **Matched** | Reason-chip cancel bottom sheet in `BookingTrackerScreen` (`PATCH /bookings/:id/cancel`). |
| **CM8 — Review Submitted** | **Matched** | Verified review confirmation snackbar + refreshed `Reviewed` badge in Bookings/Tracker. |

## Worker Screens (`W1`–`W9`, `WM1`–`WM6`)

| Screen | Status | Implementation & Notes |
|---|---|---|
| **W1 — Role Choice** | **Matched** | `RoleChoiceScreen` (Customer / Worker) + EN/Urdu support. |
| **W2 / WM2 — Phone + OTP** | **Skipped** | Replaced by Email + Password + JWT per proposal tech lock; phone stored as a profile field. |
| **W3–W5 — Voice Onboarding & Photos** | **Matched** | `WorkerVoiceOnboardingScreen`: voice/typed Urdu/English intro -> `/ai/worker-profile-from-voice` -> Confirm & edit trade/area/rate/experience -> Profile & work photo upload (`/workers/me/photos`) -> CNIC OCR Verification Form (`VerificationFormScreen` with Google ML Kit). |
| **W6 — Worker Home** | **Matched** | `WorkerShellScreen`: Salam header + Listen TTS button, big Navy `"I'm ready for work"` Available/Busy switch (`PATCH /workers/me/availability`), active job banner, Earnings / Rating / Jobs stat tiles, incoming requests + 4s polling. |
| **W7 — Worker Chat** | **Matched** | `ChatScreen` with Urdu quick-reply chips (`جی میں آ رہا ہوں`, `15 منٹ میں پہنچ جاؤں گا`, etc.), voice notes, auto-translation, and counter-price offers. |
| **W8 — Active Job** | **Matched** | `WorkerActiveJobScreen`: Auto-Busy lock banner, `Call` + `Chat`, `"I'm on the way"` with ETA picker, **4-digit Customer Start Code** entry (`POST /bookings/:id/start` with 5-attempt lockout), `"Mark Job Complete"` (`WM5`). |
| **W9 — Job Done** | **Matched** | `WorkerJobDoneScreen`: Celebration screen with cash received, Urdu/English Listen TTS button, `"Go available again"` CTA (`PATCH /workers/me/availability`). |
| **WM1 — Incoming Urgent Request** | **Matched** | `IncomingCallAlertSheet`: Full-screen Navy/Amber alert with 45s countdown ring, bundled `assets/audio/ring.wav` chime (`audioplayers`), Urdu/English TTS read-out, fair price pill, Accept / Decline. |
| **WM3 — Counter Price Sheet** | **Matched** | `CounterPriceSheet`: `- / Rs X / +` in Rs 100 steps + quick presets, zero keyboard needed, fair-range indicator. |
| **WM4 — Voice Recording Sheet** | **Matched** | `VoiceRecordSheet`: Live timer + pulsing mic using `record` package, graceful permission/fallback handling. |
| **WM5 — Confirm Complete** | **Matched** | Upgraded bottom sheet in `WorkerActiveJobScreen` (cash received stepper + optional completion photo capture) and `ConfirmJobCompleteSheetContent`. |
| **WM6 — Decline Reasons** | **Matched** | `DeclineReasonSheetContent` 2×2 icon grid mapped to `declineReasonCode` (`too_far`, `busy`, `wrong_trade`, `price_low`). |

## Admin Screens (`A1`–`A5`)

| Screen | Status | Implementation & Notes |
|---|---|---|
| **A1 — Overview** | **Matched** | `AdminShellScreen` Dashboard tab (responsive dark-navy `NavigationRail` on >=900px web/tablet + `NavigationBar` on mobile): stat cards, `WeeklyTradeChart` (`CustomPainter`), Live Worker Status bars (`Free / Busy / Offline`), `0 double-bookings` invariant badge, category breakdown, recent activity. |
| **A2 — Workers** | **Matched** | `AdminShellScreen` Verifications tab + `AdminWorkersDirectorySection` (`All / Waiting / Free / Busy / Suspended` tabs + `Suspend / Unsuspend` actions). |
| **A3 — Bookings** | **Matched** | `AdminBookingsTab`: Status counts, live booking list with worker `Free / Busy / Offline` state, `Code verified ✓` timestamp, server double-booking rule banner. |
| **A4 — Reviews & Flags** | **Matched** | `AdminFlagsTab`: AI-flagged review/price cards with `Remove / Keep / Message user` actions (`PATCH /admin/flags/:id`), Trust Score buckets, weekly moderation totals. Existing `Complaints` tab preserved alongside. |
| **A5 — Verify Worker Modal** | **Matched** | `AdminVerificationDetailScreen`: Worker info, CNIC photo, ML Kit OCR Extracted Text panel beside ID image, Approve / Reject with remark sheet & confirmation dialog. |
| **Payments (mock) / Settings** | **Skipped** | Payment gateways are explicitly out of scope in the proposal; cash-after-job is recorded in `Booking.cashReceived`. |
