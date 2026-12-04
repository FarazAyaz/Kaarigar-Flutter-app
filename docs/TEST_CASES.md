# Kaarigar Test Cases

## Phase 1: Backend Foundation & Authentication (`kaarigar-api`)

| ID | Case | Endpoint | Expected Status | Expected Behavior |
| --- | --- | --- | --- | --- |
| P1-01 | Health check | `GET /health` | `200` | `{ success: true, data: { status: "ok", database: "connected" } }` |
| P1-02 | Register customer | `POST /auth/register` | `201` | Creates customer, normalizes phone to `+92...`, returns `{ user, token }` without `passwordHash` |
| P1-03 | Register worker | `POST /auth/register` | `201` | Creates worker with `role: "worker"`, returns `{ user, token }` |
| P1-04 | Register duplicate email | `POST /auth/register` | `409` | `{ success: false, message: "An account with this email already exists." }` |
| P1-05 | Register as admin (blocked) | `POST /auth/register` | `400` | Validation rejects `role: "admin"` with clear error in `errors[]` |
| P1-06 | Register invalid payload | `POST /auth/register` | `400` | Validation fails on weak password / invalid phone / bad email with `errors[]` |
| P1-07 | Login seeded customer | `POST /auth/login` | `200` | Returns `{ user, token }` |
| P1-08 | Login seeded worker | `POST /auth/login` | `200` | Returns `{ user }` including `workerProfile` + `token` |
| P1-09 | Login seeded admin | `POST /auth/login` | `200` | Returns admin `{ user, token }` |
| P1-10 | Login wrong password | `POST /auth/login` | `401` | `{ success: false, message: "Invalid email or password." }` |
| P1-11 | Get current user (`me`) | `GET /auth/me` | `200` | Returns authenticated user profile matching token |
| P1-12 | `me` without token | `GET /auth/me` | `401` | `{ success: false, message: "Authentication required..." }` |
| P1-13 | `me` with invalid token | `GET /auth/me` | `401` | `{ success: false, message: "Invalid authentication token." }` |
| P1-14 | Logout | `POST /auth/logout` | `200` | `{ success: true, message: "Logged out successfully." }` |
| P1-15 | Admin stats as admin | `GET /admin/stats` | `200` | Returns platform counts (`totalCustomers`, `totalWorkers`, `verifiedWorkers`, etc.) |
| P1-16 | Admin stats as customer (wrong role) | `GET /admin/stats` | `403` | `{ success: false, message: "Access denied. Allowed role(s): admin." }` |
| P1-17 | Admin stats as worker (wrong role) | `GET /admin/stats` | `403` | `{ success: false, message: "Access denied. Allowed role(s): admin." }` |
| P1-18 | Unknown route | `GET /nonexistent` | `404` | `{ success: false, message: "Route not found: GET /nonexistent" }` |

## Phase 2: Flutter Design System & Core Architecture (`kaarigar-app`)

| ID | Case | Component / Layer | Expected Behavior |
| --- | --- | --- | --- |
| P2-01 | Static analysis | `flutter analyze` | Zero errors and zero warnings across `lib/` and `test/` |
| P2-02 | API JWT attachment & 401 auto-logout | `ApiClient` | Attaches `Authorization: Bearer <token>`, clears secure storage, and invokes logout callback on HTTP 401 |
| P2-03 | Offline server resilience | `ApiClient` | Translates `ClientException`/timeout into friendly `ApiException` with `isNetworkError: true` (no uncaught crash) |
| P2-04 | Role-aware router guards | `AppRouter` | Redirects unauthenticated users to `/login`, authenticated users to role home (`/customer`, `/worker`, `/admin`), and blocks cross-role access |
| P2-05 | Design Gallery (Light & Dark) | `DesignGalleryScreen` | Accessible via hidden route `/__design-gallery`; renders all 12 core widgets, typography, palette, bottom sheet, snackbars, and toggles Light/Dark cleanly |

## Phase 3: Flutter Authentication Connected to Live API (`kaarigar-app` ↔ `kaarigar-api`)

Proposal Section 11 — Authentication Test Matrix & Verified Results:

| ID | Case | Flow / Layer | Expected Behavior | Status |
| --- | --- | --- | --- | --- |
| P3-01 | First-launch Splash → Onboarding | `SplashScreen` → `OnboardingScreen` | Animated Kaarigar logo plays, checks stored JWT, detects first launch (`hasSeenOnboarding = false`), routes to 3-slide Onboarding | PASS |
| P3-02 | Onboarding shown first launch only | `OnboardingScreen` + `SecureStorageService` | Swiping/tapping through 3 slides saves `kaarigar_onboarding_seen = true`; subsequent cold starts route directly to `/login` | PASS |
| P3-03 | Role choice selection | `RoleChoiceScreen` | Allows selecting **Customer** or **Worker** only (never Admin) and passes chosen role to `/register?role=...` | PASS |
| P3-04 | Register — valid customer/worker | `RegisterScreen` → `POST /auth/register` | Validates inputs, creates account in PostgreSQL, stores 7-day JWT in `flutter_secure_storage`, routes to role shell | PASS |
| P3-05 | Register — client validation | `AppValidators` + `RegisterScreen` | Rejects invalid email, non-Pakistani phone (accepts `03XX-XXXXXXX`), password < 8 or missing letter/number, mismatched confirm password, and unchecked Terms checkbox | PASS |
| P3-06 | Register — password strength meter | `PasswordStrengthMeter` | Updates live across `Weak`, `Fair`, `Good`, and `Strong` with rule checkmarks (`8+ chars`, `Letter`, `Number`) | PASS |
| P3-07 | Register — duplicate email (409) | `AuthRepository` + `RegisterScreen` | Maps HTTP `409` cleanly to inline `"Email already registered"` banner & field error | PASS |
| P3-08 | Login — valid Customer | `LoginScreen` → `POST /auth/login` | Stores JWT and redirects to `/customer` (`Customer Portal`) with real user profile | PASS |
| P3-09 | Login — valid Worker | `LoginScreen` → `POST /auth/login` | Stores JWT and redirects to `/worker` (`Worker Portal`) showing real `workerProfile` (category, area, PKR rate, conditional `Verified` badge) | PASS |
| P3-10 | Login — valid Admin | `LoginScreen` → `POST /auth/login` | Stores JWT and redirects to `/admin` (`Admin Portal`) | PASS |
| P3-11 | Login — wrong password (401) | `AuthRepository` + `LoginScreen` | Maps HTTP `401` to inline `"Invalid email or password"` without crashing | PASS |
| P3-12 | Loading state disables submit button | `AuthProvider` (`AuthStatus.loading`) | Disables form inputs & submit CTA with spinner while request is in flight | PASS |
| P3-13 | Session restore on app restart | `SplashScreen` → `GET /auth/me` | Validates stored JWT against live API and auto-routes to matching role shell; expired JWT (401) clears storage and routes to `/login` | PASS |
| P3-14 | Cross-role redirect guard | `AppRouter` | Prevents authenticated customer/worker from accessing `/admin` or other role shells | PASS |
| P3-15 | Logout flow | `RoleShellScreen` → `POST /auth/logout` | Clears JWT from secure storage, resets `AuthProvider` to `unauthenticated`, and redirects cleanly to `/login` | PASS |
| P3-16 | Offline / server unreachable handling | `ApiClient` + `AuthProvider` | Displays friendly offline error message and retry option without uncaught exception | PASS |
| P3-17 | Forgot password UI flow | `ForgotPasswordScreen` | Validates email and displays confirmation state with Back to Sign In CTA | PASS |
| P3-18 | `UserModel` serialization | `UserModel.fromJson` / `toJson` | Preserves `id`, `name`, `email`, `phone`, `role`, `createdAt`, and optional `workerProfile` | PASS |

## Phase 4: Worker Profile, Setup Wizard & Verification (`kaarigar-api` + `kaarigar-app`)

| ID | Case | Endpoint / Screen | Expected Behavior | Status |
| --- | --- | --- | --- | --- |
| P4-01 | Fetch empty worker profile | `GET /workers/me/profile` | Returns `200` with `profile: null` for newly registered workers | PASS |
| P4-02 | Create/update worker profile | `PUT /workers/me/profile` | Upserts category, deduplicated skills, PKR rate, area, bio; ignores any client-sent `isVerified: true` | PASS |
| P4-03 | Verification before profile setup | `POST /verification` | Returns `400` requiring profile completion first | PASS |
| P4-04 | Submit verification with ID upload | `POST /verification` (multipart) | Uploads JPG/PNG/WebP/PDF via Multer to `/uploads/verifications/...`, stores `documentUrl`, returns `201` | PASS |
| P4-05 | Serve uploaded verification document | `GET /uploads/verifications/...` | Serves uploaded document with cross-origin headers | PASS |
| P4-06 | Prevent duplicate pending request | `POST /verification` | Returns `409 Conflict` when worker already has a `pending` request | PASS |
| P4-07 | Prevent re-submission when verified | `POST /verification` | Returns `409 Conflict` for already-verified workers | PASS |
| P4-08 | Fetch worker verification status | `GET /verification/me` | Returns `status` (`not_submitted` / `pending` / `approved` / `rejected`), `isVerified`, `adminRemark`, `latestRequest`, `history` | PASS |
| P4-09 | RBAC on worker endpoints | `GET /workers/me/profile`, `GET /verification/me` | Rejects `customer` role with `403 Forbidden` | PASS |
| P4-10 | Worker Shell bottom navigation | `WorkerShellScreen` | Displays `Jobs`, `Profile`, and `Reviews` tabs with live pull-to-refresh | PASS |
| P4-11 | Unverified notice banner | `UnverifiedNoticeBanner` | Clearly informs unverified workers they are not visible as Verified until admin approval; hidden once verified | PASS |
| P4-12 | Multi-step Profile Setup Wizard | `WorkerProfileWizardScreen` | 3 steps with animated progress bar (`Step 1–3 of 3`), category/area, skills/PKR rate, bio & preview → saves to API | PASS |
| P4-13 | Verification Status Tracker & Form | `VerificationStatusCard` + `VerificationFormScreen` | Shows Not Submitted / Pending / Approved / Rejected + Admin Remark, image picker for ID photo, and disables duplicates while Pending | PASS |
| P4-14 | Modular OCR plug-in hook | `IdScannerService` (`PlaceholderIdScannerService`) | Injected via Provider into `VerificationFormScreen` without coupling UI to any OCR SDK | PASS |

## Phase 5: Admin Dashboard & Worker Verification Review (`kaarigar-api` + `kaarigar-app`)

| ID | Case | Endpoint / Screen | Expected Behavior | Status |
| --- | --- | --- | --- | --- |
| P5-01 | Admin stats + recent activity | `GET /admin/stats` | Returns live counts (`totalUsers`, `totalCustomers`, `totalWorkers`, `verifiedWorkers`, `pendingVerifications`, `totalBookings`, `openComplaints`) and recent PostgreSQL activity | PASS |
| P5-02 | Filter verifications by status | `GET /admin/verifications?status=pending` | Returns matching verification requests with embedded worker profile and user details | PASS |
| P5-03 | Invalid status filter rejected | `GET /admin/verifications?status=invalid` | Returns `400 Bad Request` via Zod query validation | PASS |
| P5-04 | Reject requires admin remark | `PATCH /admin/verifications/:id` | Returns `400` when rejecting without a remark (min 5 chars) | PASS |
| P5-05 | Reject updates status & remark | `PATCH /admin/verifications/:id` | Sets `status: "rejected"`, saves `adminRemark`, keeps `worker_profiles.isVerified = false` | PASS |
| P5-06 | Block duplicate review decision | `PATCH /admin/verifications/:id` | Returns `409 Conflict` if request is already approved or rejected | PASS |
| P5-07 | Transactional approve sets Verified | `PATCH /admin/verifications/:id` | Atomically updates `verification_requests.status = "approved"` and `worker_profiles.isVerified = true` inside `prisma.$transaction` | PASS |
| P5-08 | Non-admin API access blocked (403) | `GET/PATCH /admin/*` | Customer and Worker tokens receive `403 Forbidden` across all admin endpoints | PASS |
| P5-09 | Admin Shell Dashboard & Filter Tabs | `AdminShellScreen` | Renders stat cards, live recent activity, badge on Verifications tab, and Pending/Approved/Rejected/All filters | PASS |
| P5-10 | Admin Detail + Remark Sheet + Confirm Dialog | `AdminVerificationDetailScreen` | Shows worker profile, zoomable ID image, remark bottom sheet, and confirmation dialog before calling `PATCH` | PASS |
| P5-11 | Graceful 403 handling in Flutter | `AdminProvider` | Catches HTTP `403` without crashing, sets `isForbidden = true` with clear user-facing error message | PASS |
| P5-12 | Customer redirect away from `/admin` | `AppRouter` | Authenticated customer navigating to `/admin` is redirected cleanly to `/customer` | PASS |

## Phase 6: Customer Discovery, Booking Request & Worker Jobs Lifecycle (`kaarigar-api` + `kaarigar-app`)

| ID | Case | Endpoint / Screen | Expected Behavior | Status |
| --- | --- | --- | --- | --- |
| P6-01 | Directory search, filter, sort & pagination | `GET /workers?category=&area=&q=&verified=&sort=&page=` | Returns filtered workers with computed `avgRating`, `reviewCount`, and pagination metadata | PASS |
| P6-02 | Worker detail with reviews | `GET /workers/:id` | Returns worker profile, `avgRating`, `reviewCount`, and `reviews[]` | PASS |
| P6-03 | Unverified worker booking blocked | `POST /bookings` | Rejects booking an unverified worker with `400 Bad Request` | PASS |
| P6-04 | Past date booking blocked | `POST /bookings` | Rejects non-future `scheduledDate` with `400 Bad Request` | PASS |
| P6-05 | Non-customer booking blocked | `POST /bookings` | Rejects worker/admin JWT with `403 Forbidden` | PASS |
| P6-06 | End-to-end: Admin approves → Customer books | `PATCH /admin/verifications/:id` → `POST /bookings` | Approved worker becomes discoverable as Verified and bookable (`status: "pending"`) | PASS |
| P6-07 | Booking visible to both sides | `GET /bookings/me`, `GET /bookings/incoming` | Appears in customer's Active bookings and worker's incoming Jobs | PASS |
| P6-08 | Invalid transitions rejected | `PATCH /bookings/:id/status` | Rejects `pending -> completed` and `accepted -> declined` with `400` | PASS |
| P6-09 | Valid lifecycle transitions | `PATCH /bookings/:id/status` | Enforces `pending -> accepted -> completed` and `pending -> declined` | PASS |
| P6-10 | Customer Home, Filter Sheet & Worker Detail | `CustomerShellScreen`, `WorkerDetailScreen` | Renders greeting, search, 4 category tiles, top-rated verified carousel, filter sheet, shimmer & pagination, and sticky Book Now CTA | PASS |
| P6-11 | Booking Form, Confirmation & My Bookings | `BookingFormScreen`, `BookingConfirmationScreen` | Validates future date/time, creates booking, shows confirmation, and lists under Active/Completed/Cancelled tabs | PASS |
| P6-12 | Worker Jobs Tab actions | `WorkerShellScreen` (Jobs tab) | Displays incoming requests with Accept, Decline (confirm dialog), and Mark Complete (confirm dialog) | PASS |

## Phase 7: Reviews & Complaints (`kaarigar-api` + `kaarigar-app`)

| ID | Case | Endpoint / Screen | Expected Behavior | Status |
| --- | --- | --- | --- | --- |
| P7-01 | Reject early review on Pending booking | `POST /reviews` | Returns `400`: `"You can only leave a review after the booking is marked Completed."` | PASS |
| P7-02 | Reject early review on Accepted booking | `POST /reviews` | Returns `400` rejecting pre-completion review | PASS |
| P7-03 | Block non-owner customer review | `POST /reviews` | Returns `403 Forbidden` if another customer attempts to review the booking | PASS |
| P7-04 | Reject out-of-range rating | `POST /reviews` | Zod rejects rating outside 1–5 with `400` | PASS |
| P7-05 | Create review on Completed booking | `POST /reviews` | Returns `201 Created`, updates worker average rating & review count | PASS |
| P7-06 | Block duplicate review per booking | `POST /reviews` | Returns `409 Conflict` on second review attempt for the same booking | PASS |
| P7-07 | Worker received reviews & summary | `GET /reviews/worker/me`, `WorkerShellScreen` | Displays average rating, 5→1 star breakdown bars, and received review cards | PASS |
| P7-08 | Customer files & views complaints | `POST /complaints`, `GET /complaints/me`, `MyComplaintsScreen` | Reason chips + description submit open complaint; My Complaints shows live status & admin remark | PASS |
| P7-09 | Non-admin blocked from admin complaints | `GET /admin/complaints` | Returns `403 Forbidden` for customer/worker tokens | PASS |
| P7-10 | Admin resolves/dismisses complaint | `PATCH /admin/complaints/:id`, `AdminShellScreen` | Filters Open/Resolved/Dismissed/All; resolves/dismisses with required remark + confirm dialog | PASS |
| P7-11 | Block re-deciding resolved complaint | `PATCH /admin/complaints/:id` | Returns `409 Conflict` if already resolved or dismissed | PASS |

---

## Proposal Section 11 — Final Verification Matrix (Expected vs Actual)

Executed across live `kaarigar-api` + PostgreSQL (`verify_phase1..8` scripts) and `kaarigar-app` (`flutter analyze`: 0 issues; `flutter test`: 25/25 passed).

| Sec 11 Case | Test Action | Expected Result | Actual Result | Visual / Evidence Notes | Status |
| --- | --- | --- | --- | --- | --- |
| **Valid Login** | `POST /auth/login` with seeded customer, worker, admin in `LoginScreen` | HTTP `200`, 7-day JWT saved to `flutter_secure_storage`, zero `passwordHash` in response, auto-redirect to role shell | HTTP `200`, token persisted, redirected cleanly to Customer Home / Worker Jobs / Admin Dashboard; session restored on reload via `GET /auth/me` | Verified live screenshot of authenticated Worker Portal (`Imran Malik` + `Verified` badge) | **PASS** |
| **Wrong Credentials** | `POST /auth/login` with wrong password (`WrongPass123`) | HTTP `401`, friendly inline error `"Invalid email or password"`, submit CTA re-enabled | HTTP `401` returned; `InlineErrorBanner` rendered `"Invalid email or password"` with zero crash | Verified live against `http://localhost:5000` & in `test/auth_test.dart` | **PASS** |
| **Empty Fields** | Submit `LoginScreen` / `RegisterScreen` with blank inputs | Client Dart validators block request and show inline field errors | `"Email address is required"` & `"Password is required"` shown inline; API also returns HTTP `400` with Zod `errors[]` if called directly | Verified in `test/polish_and_models_test.dart` & `verify_phase8_security.js` | **PASS** |
| **Duplicate Account** | `POST /auth/register` using existing email `areeba.khan@demo.kaarigar.pk` | HTTP `409 Conflict`, mapped inline to `"Email already registered"` | HTTP `409` returned; `RegisterScreen` displayed `"Email already registered"` banner & email field error | Verified in `test/auth_test.dart` & `verify_phase8_security.js` | **PASS** |
| **403 Forbidden (RBAC)** | Customer/Worker token calls `GET /admin/stats`, `GET /admin/verifications`, `GET /admin/complaints`, or navigates to `/admin` | API returns HTTP `403`; Flutter `AppRouter` redirects customer to `/customer` and `AdminProvider` handles `403` with friendly `"Admin Access Required"` error | All admin endpoints returned HTTP `403`; app redirected customer cleanly and never crashed | Verified in `verify_phase5_api.js`, `verify_phase8_security.js`, & `test/admin_test.dart` | **PASS** |
| **401 / Expired Token** | Call `GET /auth/me` with missing, malformed, or expired JWT | API returns HTTP `401`; `ApiClient` clears `flutter_secure_storage` and triggers auto-logout to `/login` | HTTP `401` returned (`"Token expired. Please log in again."`); `ApiClient` cleared stored token and invoked `onUnauthorized` | Verified in `verify_phase1.js`, `verify_phase8_security.js`, & `test/widget_test.dart` | **PASS** |
| **Early Review Rejected** | Customer calls `POST /reviews` on `Pending` or `Accepted` booking | API rejects with HTTP `400` clear message; UI hides `"Leave Review"` until `Completed` | HTTP `400` `"You can only leave a review after the booking is marked Completed."`; UI only renders `"Leave Review"` on Completed tab | Verified in `verify_phase7_api.js` & `test/feedback_test.dart` | **PASS** |
| **Booking Status Update** | Worker transitions `Pending -> Accepted -> Completed` and `Pending -> Declined`; attempt invalid `Pending -> Completed` | Valid transitions return HTTP `200` and update `StatusPill`; invalid transitions return HTTP `400` | All valid transitions persisted & updated UI immediately; invalid transitions (`pending -> completed`, `accepted -> declined`) rejected with HTTP `400` | Verified in `verify_phase6_api.js` & `test/customer_booking_test.dart` | **PASS** |
| **Server Unavailable (Offline)** | Trigger Login, Splash session restore, or directory load while API is unreachable | App catches `ClientException`/timeout, displays friendly `"Server Unreachable"` / offline message with **Try Again** CTA, zero crash | Friendly `ErrorState` and `InlineErrorBanner` displayed with working Retry button; stored token preserved on Splash offline retry | Verified in `test/polish_and_models_test.dart` & `test/widget_test.dart` | **PASS** |
| **Small Screen, Large Font & Dark Mode** | Render screens at `320×568` with `1.35x` text scaling and Dark Theme | Zero `RenderFlex` overflow exceptions and high contrast readability | `0` overflow exceptions across `320×568`, `1.35x` text scale, and Dark theme | Verified in `test/polish_and_models_test.dart` & Design Gallery visual review | **PASS** |


---

## Kaarigar v3 Extended Verification Matrix (Automated & Live Verified)

| ID | Category | Test Case | Expected Result | Actual Result | Status |
|---|---|---|---|---|---|
| **V3-01** | Booking Engine | `GET /workers?availableNow=true&category=ac&fromArea=G-10&sort=distance` | Returns only available verified AC techs with `distanceKm`, `etaMinutes`, `startingPrice` | Passed in `tests/phase2_booking_engine.test.js` | **PASS** |
| **V3-02** | Availability | Unverified worker calls `PATCH /workers/me/availability {isAvailable:true}` | Rejected with HTTP `400` | HTTP `400` returned | **PASS** |
| **V3-03** | Double-Booking | Customer 2 books worker who just accepted Customer 1's job | HTTP `409` with `code: "WORKER_BUSY"` and `data.alternatives[]` | HTTP `409 WORKER_BUSY` + alternatives list returned | **PASS** |
| **V3-04** | Start Code | Worker sees `startCode: null`; customer sees 4-digit code; 5 wrong attempts lock (`429 START_CODE_LOCKED`); correct code -> `in_progress` | Security & lockout enforced | Verified in `tests/phase2_booking_engine.test.js` | **PASS** |
| **V3-05** | Offers | Worker creates price offer -> Customer accepts -> `agreedPrice` updated | `201` offer, `200` accept, `agreedPrice` updated | Verified in `tests/phase2_booking_engine.test.js` | **PASS** |
| **V3-06** | Polling Chat | Text message EN↔UR auto-translation, `?after=` incremental polling, `PATCH /read`, multipart WAV voice upload, `403` for outsiders, `400` for non-audio | All checks pass | Verified in `tests/phase3_chat_uploads.test.js` | **PASS** |
| **V3-07** | AI & Cache | `POST /ai/diagnose` returns grounded PKR range + `source`, second call hits `AiCache` (`cached: true`); `/ai/translate`, `/ai/worker-profile-from-voice`, `/workers/:id/review-summary`, `/ai/worker-job-line`, 6-trade `/agent/parse` | All endpoints succeed with AI or deterministic fallback | Verified in `tests/phase4_ai_service.test.js` | **PASS** |
| **V3-08** | Admin RBAC | Customer calls `/admin/overview`, `/admin/workers`, `/admin/bookings`, `/admin/flags`, `/admin/trust`; Admin succeeds & toggles suspend/unsuspend | `403` for customer; `200` with `doubleBookingCount: 0` for admin | Verified in `tests/phase7_admin_console.test.js` | **PASS** |
| **V3-09** | Security Audit | Invalid login `401`, duplicate register `409`, invalid JWT `401`, early review on pending booking `400`, zero `passwordHash` in any response, zero `GEMINI_API_KEY` in `kaarigar-app/lib` | Zero leaks, all guards enforced | Verified in `tests/phase9_security_e2e.test.js` | **PASS** |
| **V3-10** | Flutter UI & A11y | `CounterPriceSheet` (360×640, Urdu RTL, `1.3x` text scale), `ChatBubble`, `WeeklyTradeChart`, `LocaleProvider` Urdu `height >= 1.8`, plus all 31 core auth/customer/worker/admin/OCR/voice tests | 35/35 Flutter tests passing, `flutter analyze` 0 issues | Verified via `flutter test` & `flutter analyze` | **PASS** |
