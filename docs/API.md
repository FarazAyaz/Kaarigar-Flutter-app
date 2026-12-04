# Kaarigar API Documentation

Base URL (local development): `http://localhost:5000`

## Conventions

### Response Envelope
Every endpoint returns a consistent JSON envelope:

- **Success with payload**:
  ```json
  {
    "success": true,
    "data": {}
  }
  ```
- **Success with message only** (e.g. logout):
  ```json
  {
    "success": true,
    "message": "Logged out successfully."
  }
  ```
- **Error**:
  ```json
  {
    "success": false,
    "message": "Human-readable error message",
    "errors": [
      { "field": "email", "message": "Please provide a valid email address" }
    ]
  }
  ```
  (`errors` is included on validation failures.)

### Authentication & Authorization
- Protected endpoints require the header:
  ```http
  Authorization: Bearer <jwt_token>
  ```
- JWTs expire after `7d` (configurable via `JWT_EXPIRES_IN`).
- Missing, malformed, or expired tokens return `401 Unauthorized`.
- Valid tokens without the required role return `403 Forbidden`.

---

## Health

### `GET /health`
Verifies API availability and PostgreSQL connectivity.

- **Auth**: Public
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "status": "ok",
      "service": "kaarigar-api",
      "database": "connected",
      "timestamp": "2026-12-03T16:40:00.000Z"
    }
  }
  ```

---

## Authentication

### `POST /auth/register`
Registers a new `customer` or `worker` account. Attempting to register as `admin` is strictly rejected.

- **Auth**: Public
- **Request Body**:
  ```json
  {
    "name": "Hamza Tariq",
    "email": "hamza.tariq@example.com",
    "phone": "03001234567",
    "password": "Password123",
    "role": "customer"
  }
  ```
  - `name`: string, 2–100 characters
  - `email`: valid email, normalized to lowercase
  - `phone`: valid Pakistani mobile number (`+923XXXXXXXXX` or `03XXXXXXXXX`, normalized to `+923XXXXXXXXX`)
  - `password`: 8–72 characters, at least 1 letter and 1 number
  - `role`: `"customer"` (default) or `"worker"` — `"admin"` is never accepted
- **Response `201 Created`**:
  ```json
  {
    "success": true,
    "data": {
      "user": {
        "id": "uuid",
        "name": "Hamza Tariq",
        "email": "hamza.tariq@example.com",
        "phone": "+923001234567",
        "role": "customer",
        "createdAt": "2026-12-03T16:40:00.000Z",
        "workerProfile": null
      },
      "token": "<jwt>"
    }
  }
  ```
- **Error Responses**:
  - `400 Bad Request` — Validation failed (e.g. invalid email, weak password, invalid role such as `"admin"`)
  - `409 Conflict` — Email already registered

---

### `POST /auth/login`
Authenticates an existing `customer`, `worker`, or `admin` account and returns a 7-day JWT.

- **Auth**: Public
- **Request Body**:
  ```json
  {
    "email": "areeba.khan@demo.kaarigar.pk",
    "password": "Kaarigar!Demo#2026"
  }
  ```
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "user": {
        "id": "uuid",
        "name": "Areeba Khan",
        "email": "areeba.khan@demo.kaarigar.pk",
        "phone": "+923215551001",
        "role": "customer",
        "createdAt": "2026-12-03T16:38:00.000Z",
        "workerProfile": null
      },
      "token": "<jwt>"
    }
  }
  ```
- **Error Responses**:
  - `400 Bad Request` — Missing or invalid email/password format
  - `401 Unauthorized` — Wrong password or unknown email (`"Invalid email or password."`)

---

### `GET /auth/me`
Returns the authenticated user's profile (including `workerProfile` if the user is a worker with a profile).

- **Auth**: Bearer Token (`customer`, `worker`, `admin`)
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "user": {
        "id": "uuid",
        "name": "Imran Malik",
        "email": "imran.electrician@demo.kaarigar.pk",
        "phone": "+923005552001",
        "role": "worker",
        "createdAt": "2026-12-03T16:38:00.000Z",
        "workerProfile": {
          "id": "uuid",
          "category": "electrician",
          "skills": ["UPS Installation", "House Wiring", "Circuit Breaker Repair"],
          "rate": 1500,
          "area": "G-10",
          "bio": "Certified residential electrician with 8 years of experience across Islamabad sectors.",
          "isVerified": true
        }
      }
    }
  }
  ```
- **Error Responses**:
  - `401 Unauthorized` — Missing, invalid, or expired token

---

### `POST /auth/logout`
Acknowledges logout for stateless JWT clients (Flutter app deletes the JWT from `flutter_secure_storage`).

- **Auth**: Bearer Token (`customer`, `worker`, `admin`)
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "message": "Logged out successfully."
  }
  ```
- **Error Responses**:
  - `401 Unauthorized` — Missing, invalid, or expired token

---

## Worker Profile & Verification

### `GET /workers/me/profile`
Returns the authenticated worker's profile (including `reviewCount`, `ratingAverage`, and latest verification summary) or `profile: null` if setup has not been completed yet.

- **Auth**: Bearer Token (`worker` only)
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "profile": {
        "id": "uuid",
        "userId": "uuid",
        "category": "electrician",
        "skills": ["UPS Installation", "House Wiring"],
        "rate": 1500,
        "area": "G-10",
        "bio": "Certified residential electrician.",
        "isVerified": true,
        "reviewCount": 0,
        "ratingAverage": 0,
        "latestVerification": {
          "id": "uuid",
          "status": "approved",
          "adminRemark": "Identity and trade certificate verified.",
          "documentUrl": null,
          "createdAt": "2026-12-03T16:38:00.000Z"
        }
      },
      "user": {
        "id": "uuid",
        "name": "Imran Malik",
        "email": "imran.electrician@demo.kaarigar.pk",
        "phone": "+923005552001",
        "role": "worker"
      }
    }
  }
  ```

### `PUT /workers/me/profile`
Creates or updates the authenticated worker's profile. Workers cannot modify `isVerified` directly.

- **Auth**: Bearer Token (`worker` only)
- **Request Body**:
  ```json
  {
    "category": "electrician",
    "skills": ["UPS Installation", "House Wiring"],
    "rate": 1500,
    "area": "G-10",
    "bio": "8 years residential electrical experience across Islamabad."
  }
  ```
- **Response `200 OK`**: `{ "success": true, "data": { "profile": { ... } } }`
- **Error Responses**: `400` validation error, `403` non-worker role.

### `POST /verification`
Submits a worker verification request. Accepts `multipart/form-data` (for optional CNIC/ID upload under field `document` saved to `/uploads/verifications/...`) or `application/json`.

- **Auth**: Bearer Token (`worker` only)
- **Fields**:
  - `identityDetails`: string (5–300 chars, e.g. `CNIC: 61101-1234567-1 | Name: Imran Ali`)
  - `extractedText` *(optional)*: string (max 4000 chars) — raw on-device ML Kit OCR text extracted from the CNIC photo, shown beside the ID photo on the Admin review screen
  - `skillDetails`: string (10–1000 chars, trade experience/certifications)
  - `document` *(optional file)*: JPG, PNG, WebP, or PDF (max 5 MB), stored at `documentUrl`
- **Business Rules**:
  - Requires an existing `worker_profiles` record (`400` otherwise).
  - Prevents duplicate pending requests (`409 Conflict`).
  - Rejects re-submission if worker is already verified (`409 Conflict`).
- **Response `201 Created`**: `{ "success": true, "data": { "verification": { ... } } }`

### `GET /verification/me`
Returns the authenticated worker's current verification status (`not_submitted`, `pending`, `approved`, `rejected`), `isVerified`, `adminRemark`, `latestRequest`, and `history`.

- **Auth**: Bearer Token (`worker` only)
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "hasProfile": true,
      "status": "pending",
      "isVerified": false,
      "adminRemark": null,
      "latestRequest": {
        "id": "uuid",
        "workerId": "uuid",
        "identityDetails": "CNIC: 61101-7654321-1",
        "skillDetails": "8 years residential carpentry.",
        "documentUrl": "/uploads/verifications/id-1764784000000-ab12cd34.png",
        "status": "pending",
        "adminRemark": null,
        "createdAt": "2026-12-03T17:46:00.000Z"
      },
      "history": [ ... ]
    }
  }
  ```

---

## Worker Discovery & Bookings

### `GET /workers`
Lists worker profiles with filters, keyword search, sorting, computed `avgRating` & `reviewCount`, and pagination.

- **Auth**: Public
- **Query Params**:
  - `category`: `electrician | plumber | carpenter | painter`
  - `area`: substring match (e.g. `G-10`, `Saddar`, `DHA`)
  - `q`: searches name, skills, category, area, bio
  - `verified`: `true | false`
  - `minRating`: `0`–`5`
  - `maxRate`: integer (PKR)
  - `sort`: `rating | rate | rate_desc`
  - `page`: integer (default `1`), `limit`: integer (default `10`, max `50`)
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "workers": [ ... ],
      "pagination": { "page": 1, "limit": 10, "total": 6, "totalPages": 1, "hasMore": false }
    }
  }
  ```

### `GET /workers/:id`
Returns a worker's full profile, `avgRating`, `reviewCount`, and customer `reviews[]`.

- **Auth**: Public
- **Response `200 OK`**: `{ "success": true, "data": { "worker": { ..., "reviews": [...] } } }`

### `POST /bookings`
Creates a new `pending` service booking. Validates future `scheduledDate`, worker existence, and that the worker is verified (`isVerified = true`).

- **Auth**: Bearer Token (`customer` only)
- **Request Body**:
  ```json
  {
    "workerId": "worker-profile-uuid",
    "description": "Install 3kW UPS and backup socket in living room.",
    "address": "House 14, Street 6, G-10/2 Islamabad",
    "scheduledDate": "2026-12-10T14:00:00.000Z"
  }
  ```
- **Response `201 Created`**: `{ "success": true, "data": { "booking": { ... } } }`
- **Error Responses**: `400` past date / unverified worker / validation error, `403` non-customer, `404` worker not found.

### `GET /bookings/me`
Returns the authenticated customer's bookings (optional `?status=pending|accepted|completed|declined`).

- **Auth**: Bearer Token (`customer` only)
- **Response `200 OK`**: `{ "success": true, "data": { "bookings": [ ... ] } }`

### `GET /bookings/incoming`
Returns incoming bookings assigned to the authenticated worker (optional `?status=`).

- **Auth**: Bearer Token (`worker` only)
- **Response `200 OK`**: `{ "success": true, "data": { "bookings": [ ... ] } }`

### `PATCH /bookings/:id/status`
Updates a booking's status enforcing valid transitions only:
- `pending -> accepted`
- `pending -> declined` (accepts optional `declineReason`, shown to the customer on the Booking Tracker)
- `accepted -> completed`

- **Auth**: Bearer Token (`worker` only — must own the booking)
- **Request Body**: `{ "status": "accepted" | "declined" | "completed", "declineReason"?: "Too far away" }`
- **Response `200 OK`**: `{ "success": true, "data": { "booking": { ... } } }`
- **Error Responses**: `400` invalid transition, `403` not assigned worker / wrong role, `404` booking not found.

### `PATCH /bookings/:id/cancel`
Allows the customer who created a `pending` booking to cancel it before acceptance (`status` becomes `declined`, `declineReason` becomes `"Cancelled by customer"`).

- **Auth**: Bearer Token (`customer` only — must own the booking)
- **Response `200 OK`**: `{ "success": true, "data": { "booking": { ... } } }`

### `GET /bookings/:id`
Returns a single booking with worker, customer, `declineReason`, and review status (accessible to the booking's customer, assigned worker, or admin).

---

## Reviews & Complaints

### `POST /reviews`
Submits a customer rating (1–5) and comment for a completed booking.

- **Auth**: Bearer Token (`customer` only)
- **Request Body**:
  ```json
  {
    "bookingId": "booking-uuid",
    "rating": 5,
    "comment": "Punctual and clean UPS installation."
  }
  ```
- **Business Rules**:
  - Allowed **only** when booking status is `completed` (early reviews return `400`: `"You can only leave a review after the booking is marked Completed."`).
  - Allowed **only** by that booking's customer (`403` otherwise).
  - Allowed **once per booking** (`409` on duplicate).
- **Response `201 Created`**: `{ "success": true, "data": { "review": { ... } } }`

### `GET /reviews/worker/me`
Returns the authenticated worker's received reviews, `avgRating`, `reviewCount`, and 5→1 star `distribution`.

- **Auth**: Bearer Token (`worker` only)
- **Response `200 OK`**: `{ "success": true, "data": { "avgRating": 4.8, "reviewCount": 5, "distribution": { "5": 4, "4": 1, "3": 0, "2": 0, "1": 0 }, "reviews": [...] } }`

### `POST /complaints`
Files a complaint against a worker profile (`status: "open"`).

- **Auth**: Bearer Token (`customer` only)
- **Request Body**: `{ "workerId": "worker-profile-uuid", "description": "..." }`
- **Response `201 Created`**: `{ "success": true, "data": { "complaint": { ... } } }`

### `GET /complaints/me`
Lists complaints filed by the authenticated customer with current status and `adminRemark`.

- **Auth**: Bearer Token (`customer` only)
- **Response `200 OK`**: `{ "success": true, "data": { "complaints": [ ... ] } }`

### `GET /admin/complaints?status=`
Lists complaints across all customers & workers (optional `?status=all|open|in_review|resolved|dismissed`).

- **Auth**: Bearer Token (`admin` only — `403` for others)
- **Response `200 OK`**: `{ "success": true, "data": { "complaints": [ ... ] } }`

### `PATCH /admin/complaints/:id`
Resolves or dismisses an open complaint with a required `adminRemark` (min 5 chars).

- **Auth**: Bearer Token (`admin` only — `403` for others)
- **Request Body**: `{ "status": "resolved" | "dismissed", "adminRemark": "..." }`
- **Response `200 OK`**: `{ "success": true, "data": { "complaint": { ... } } }`
- **Error Responses**: `400` validation error, `403` non-admin, `404` not found, `409` already resolved/dismissed.

---

## Admin (Role-Protected — `admin` only, `403` for others)

### `GET /admin/stats`
Returns platform-wide aggregate counts, `bookingsByCategory` (`{ electrician, plumber, carpenter, painter }`) for the Overview bar chart, plus the latest 8 `recentActivity` events.

### `GET /admin/workers?status=all|pending|verified|rejected`
Lists all registered workers with verification status, rating, review count, and latest verification request ID.

- **Auth**: Bearer Token (`admin` only)
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "totalUsers": 10,
      "totalCustomers": 3,
      "totalWorkers": 6,
      "verifiedWorkers": 4,
      "pendingVerifications": 2,
      "totalBookings": 0,
      "openComplaints": 0,
      "recentActivity": [
        {
          "id": "uuid",
          "type": "verification",
          "title": "Waqas Hussain · plumber",
          "subtitle": "Verification pending (DHA)",
          "status": "pending",
          "referenceId": "uuid",
          "createdAt": "2026-12-03T16:38:00.000Z"
        }
      ]
    }
  }
  ```

### `GET /admin/verifications?status=`
Lists worker verification requests including embedded worker profile and user details.

- **Auth**: Bearer Token (`admin` only)
- **Query Params**: `status` *(optional)* — `all`, `pending`, `approved`, or `rejected`
- **Response `200 OK`**: `{ "success": true, "data": { "verifications": [ ... ] } }`
- **Error Responses**: `400` invalid status, `401` unauthenticated, `403` non-admin role.

### `GET /admin/verifications/:id`
Returns a single verification request with full worker and user details.

- **Auth**: Bearer Token (`admin` only)
- **Response `200 OK`**: `{ "success": true, "data": { "verification": { ... } } }`

### `PATCH /admin/verifications/:id`
Approves or rejects a `pending` verification request inside a PostgreSQL transaction. Approving atomically sets `worker_profiles.isVerified = true`.

- **Auth**: Bearer Token (`admin` only)
- **Request Body**:
  ```json
  {
    "status": "approved",
    "adminRemark": "CNIC and trade references verified."
  }
  ```
  - `status`: `"approved"` or `"rejected"`
  - `adminRemark`: optional on approve; required (min 5 chars) on reject
- **Response `200 OK`**: `{ "success": true, "data": { "verification": { ... } } }`
- **Error Responses**: `400` validation error, `403` non-admin role, `404` not found, `409` already reviewed.

---

## Seeded Demo Accounts

Passwords are configured in `kaarigar-api/.env` (`ADMIN_PASSWORD` and `DEMO_USER_PASSWORD`).

| Role | Name | Email | Category / Area | Verified |
| --- | --- | --- | --- | --- |
| `admin` | Kaarigar Admin | `admin@kaarigar.pk` | — | — |
| `customer` | Areeba Khan | `areeba.khan@demo.kaarigar.pk` | — | — |
| `customer` | Bilal Ahmed | `bilal.ahmed@demo.kaarigar.pk` | — | — |
| `customer` | Zainab Tariq | `zainab.tariq@demo.kaarigar.pk` | — | — |
| `worker` | Imran Malik | `imran.electrician@demo.kaarigar.pk` | `electrician` / `G-10` | Yes |
| `worker` | Tariq Mahmood | `tariq.plumber@demo.kaarigar.pk` | `plumber` / `F-8` | Yes |
| `worker` | Kamran Siddiqui | `kamran.carpenter@demo.kaarigar.pk` | `carpenter` / `Saddar` | Yes |
| `worker` | Nadeem Abbas | `nadeem.painter@demo.kaarigar.pk` | `painter` / `Bahria Town` | Yes |
| `worker` | Salman Raza | `salman.electrician@demo.kaarigar.pk` | `electrician` / `Satellite Town` | No (Pending) |
| `worker` | Waqas Hussain | `waqas.plumber@demo.kaarigar.pk` | `plumber` / `DHA` | No (Pending) |


---

## Voice Agent (Phase 9b — Server-Side LLM Parsing)

### `POST /agent/parse`
Parses a customer's spoken English, Urdu, or Roman-Urdu home-service request into structured booking/search fields using a server-side LLM API (`GEMINI_API_KEY` or `OPENAI_API_KEY` stored only on the server, never in the Flutter app) with a deterministic bilingual fallback when no API key is configured.

- **Auth**: Bearer Token (`customer` or `admin`; returns `403` for `worker`, `401` when unauthenticated)
- **Rate Limit**: 40 requests / 15 min (`AGENT_RATE_LIMIT_MAX`)
- **Request Body**:
  ```json
  {
    "transcript": "I need a plumber in F-8 tomorrow at 3pm for kitchen pipe leak",
    "locale": "en-US",
    "timezoneOffsetMinutes": 300
  }
  ```
- **Response `200 OK`**:
  ```json
  {
    "success": true,
    "data": {
      "category": "plumber",
      "area": "F-8",
      "date": "2026-12-05T10:00:00.000Z",
      "description": "I need a plumber in F-8 tomorrow at 3pm for kitchen pipe leak",
      "confidence": 0.95,
      "lowConfidence": false,
      "replyText": "Got it! Looking for a verified plumber in F-8 for Sat, Dec 5, 3:00 PM. Please confirm to continue.",
      "transcript": "I need a plumber in F-8 tomorrow at 3pm for kitchen pipe leak",
      "locale": "en-US",
      "source": "gemini"
    }
  }
  ```
- **Low-Confidence Handling**: When `confidence < 0.65` or neither `category` nor `area` can be determined, returns `lowConfidence: true` and a clarifying `replyText` so the app highlights editable review fields before applying.


---

## Phase 2 (v3) — Booking Engine, Availability, Start Code & Price Offers

- `GET /workers` — Extended query params: `availableNow=true|false`, `fromArea`, `maxDistanceKm`, `minRating`, `category` (6 trades: `electrician|plumber|ac|carpenter|mechanic|painter`), `sort=distance|rating|price|rate`. Returns `distanceKm`, `etaMinutes`, `startingPrice`, `isAvailable`, `jobsCompleted`, `onTimePercent`, `experienceYears`, `trustScore`, `aiReviewSummary`, `profilePhotoUrl`, `workPhotoUrls`.
- `GET /workers/me/availability` — Worker availability & active job status.
- `PATCH /workers/me/availability` — Toggle `{ isAvailable: boolean }` (blocked if unverified `400`, suspended `403`, or active job `409`).
- `POST /bookings` — Extended with `urgency (now|today|scheduled)`, `priceMin`, `priceMax`, `photoUrls[]`, `voiceNoteUrl`, `voiceTranscript`, `aiDiagnosis`. Returns `409` with `code: "WORKER_BUSY"` and `data.alternatives[]` when the worker is unavailable or busy. Sets `requestExpiresAt` (+45s for `now`, +10min otherwise).
- `GET /bookings/me?tab=active|past|cancelled` — Customer bookings by tab.
- `GET /bookings/incoming?onlyPending=true` — Worker incoming bookings (auto-expires stale pending requests).
- `GET /bookings/:id` — Single booking detail; strips `startCode` for workers.
- `PATCH /bookings/:id/accept` — Atomic transaction (`FOR UPDATE` row lock) preventing double-booking, generates 4-digit `startCode`, sets `worker.isAvailable = false`.
- `PATCH /bookings/:id/decline` — Body `{ declineReasonCode: too_far|busy|wrong_trade|price_low|other, declineReason? }`. Never penalizes rating/trust score.
- `PATCH /bookings/:id/on-the-way` — Body `{ etaMinutes? }`. Transitions `accepted -> on_the_way`.
- `POST /bookings/:id/start` — Body `{ code: "1234" }`. Verifies 4-digit start code (max 5 failed attempts -> `429 START_CODE_LOCKED`), transitions `accepted|on_the_way -> in_progress`.
- `PATCH /bookings/:id/complete` — Body `{ cashReceived?, completionPhotoUrl? }`. Transitions `in_progress -> completed`, increments `jobsCompleted`, updates `onTimePercent`.
- `PATCH /bookings/:id/cancel` — Customer cancel in `pending|accepted|on_the_way`, freeing worker if no other active job.
- `POST /bookings/:id/offers` & `PATCH /offers/:id` — Create/accept/reject/counter price offers; auto-creates `ReviewFlag` when offer is >40% above fair max.


---

## Phase 3 (v3) — Polling Chat, Voice Notes & Media Uploads

- `GET /bookings/:id/messages?after=<iso>` — Poll messages for a booking (participant-only or admin). Returns `{ messages, offers, bookingStatus, agreedPrice, priceMin, priceMax, serverTime }`.
- `POST /bookings/:id/messages` — Send text JSON `{ body }` or multipart voice note (`audio`, max 2 MB, audio MIME allow-list, saved under `/uploads/voice/`). Rate-limited (`chatRateLimiter`), participant-only (`403` for outsiders), auto-translates EN↔UR with graceful fallback.
- `PATCH /bookings/:id/messages/read` — Marks counterpart messages as read (`readAt`).
- `GET /messages/threads` — Lists authenticated user's booking chat threads with `unreadCount` and `lastMessage`.
- `POST /workers/me/photos` — Multipart worker photo upload (`profilePhoto` + up to 4 `workPhotos`, saved under `/uploads/workers/`).
- `PATCH /bookings/:id/complete` — Also accepts optional multipart `completionPhoto` (saved under `/uploads/completions/`).


---

## Phase 4 (v3) — Server-Side Gemini AI Service, Caching & Review Flags

- `POST /ai/diagnose` — JSON or multipart (`text?`, `photos[]` up to 3, `audio?`, `locale`). Returns `{ issueTitle, explanation, urduBrief, confidence, category, urgencySuggestion, priceMin, priceMax, currency: "PKR", source: "ai"|"fallback", cached }`.
- `POST /ai/transcribe` — Multipart `audio` -> `{ transcript, language, source }`.
- `POST /ai/translate` — `{ text, from, to }` -> `{ translatedText, from, to, source, cached }`.
- `POST /ai/worker-profile-from-voice` — Spoken/typed worker onboarding extraction -> `{ name, category, experienceYears, area, rate, skills[], bioEn, bioUr, source }`.
- `GET /workers/:id/review-summary` — Cached AI summary of worker reviews on `WorkerProfile.aiReviewSummary`.
- `POST /ai/worker-job-line` — `{ workerId }` -> `{ line, source, cached }`.
- `POST /reviews` — Extended with `qualityRating`, `punctualityRating`, `priceRating`, `behaviourRating`, `tags[]`, optional multipart `voice` audio; recalculates `trustScore` and inserts `ReviewFlag` on abusive or burst spam reviews.
- `POST /agent/parse` — Extended to all 6 categories (`electrician`, `plumber`, `ac`, `carpenter`, `mechanic`, `painter`) + `intent: "book" | "search" | "diagnose"`.


---

## Phase 7 (v3) — Responsive Admin Console (`A1`–`A5`)

All routes strictly enforce `authenticate + authorize('admin')` (`403` for customers/workers):
- `GET /admin/overview` — Live worker online/free/busy/offline counts, double-booking invariant count, 7-day stacked trade series (`weeklyByTrade`), recent bookings, and open AI alerts.
- `GET /admin/workers?tab=all|waiting|free|busy|suspended&q=` — Searchable workers directory with live status & trust scores.
- `PATCH /admin/workers/:id/suspend` & `PATCH /admin/workers/:id/unsuspend` — Suspend (forces offline) or restore a worker account.
- `GET /admin/bookings?status=&category=&q=&page=` — Live bookings list with worker live status & start-code verification timestamp.
- `GET /admin/flags?status=&type=` & `PATCH /admin/flags/:id` (`{ action: remove|keep|message, remark? }`) — AI moderation flags (`remove` hides review & recalculates `trustScore`; `message` sends system message).
- `GET /admin/trust` — Worker trust-score buckets and weekly review moderation totals.
