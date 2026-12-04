# Kaarigar — Verified Home Services Marketplace (Islamabad & Rawalpindi)

**Air University · Mobile Computing Semester Project**

Kaarigar connects households across **Islamabad & Rawalpindi** (G-10, F-8, Saddar, Bahria Town, Satellite Town, DHA) with admin-verified **electricians, plumbers, carpenters, and painters**. Every piece of data comes live from PostgreSQL via a role-protected REST API.

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| **Mobile App (`kaarigar-app/`)** | Flutter + Dart (null-safe), `provider`, `http`, built-in `Navigator` (named routes + role guards), `flutter_secure_storage`, `google_fonts` (Plus Jakarta Sans), `flutter_svg`, `image_picker`, `shimmer`, `intl`, plus Phase 8/9 `google_mlkit_text_recognition` (CNIC OCR) & `speech_to_text` + `flutter_tts` (English/Urdu voice agent) |
| **Backend API (`kaarigar-api/`)** | Node.js, Express 5, Prisma ORM, PostgreSQL, JWT (`7d`), `bcrypt` (12 rounds), `zod` validation, `helmet`, `cors`, `express-rate-limit`, `multer`, `morgan` |
| **Roles** | `customer`, `worker`, `admin` (RBAC enforced on both Express middleware and Flutter `AppRouter` named-route guards) |
| **Design Tokens (v2)** | Navy `#1B1F4B`, Deep Navy `#0E1130`, Amber `#FFB703`, Warm Cream `#FFF8EC`, Lavender `#EAEAF5`, Warm Beige `#E7E1D9`, Danger `#E5484D`, Plus Jakarta Sans, 20px cards with 1px warm border, EN / اردو RTL support |

---

## Monorepo Structure

```text
kaarigar/
├── kaarigar-api/                  # Node.js + Express + Prisma backend
│   ├── prisma/
│   │   ├── schema.prisma          # 6 tables, 5 enums, relations & indexes
│   │   ├── migrations/            # PostgreSQL migrations
│   │   └── seed.js                # Idempotent admin + demo customers/workers seed
│   └── src/
│       ├── controllers/           # auth, worker, verification, booking, review, complaint, admin
│       ├── middleware/            # authenticate, authorize, validate, upload, rateLimiter, errorHandler
│       ├── routes/                # REST endpoints
│       ├── services/              # Business logic & Prisma transactions
│       ├── validators/            # Zod schemas
│       └── utils/                 # env, prisma, jwt, AppError, response
├── kaarigar-app/                  # Clean feature-first Flutter app
│   ├── assets/icon/               # Branded launcher icon & splash logo
│   ├── lib/
│   │   ├── core/                  # theme, router, network, storage, utils, widgets
│   │   ├── features/              # auth, customer, worker, bookings, feedback, admin, design_gallery
│   │   └── services/              # Modular future hooks (IdScannerService for CNIC OCR, AI voice agent)
│   └── test/                      # 25 unit & widget tests across all features
└── docs/
    ├── API.md                     # Complete REST API specification
    ├── SCHEMA.md                  # PostgreSQL schema & relations documentation
    ├── DESIGN_SYSTEM.md           # Palette, typography & widget catalog
    ├── TEST_CASES.md              # Proposal Section 11 verification matrix
    ├── DEMO_SCRIPT.md             # Proposal Section 15 live presentation walkthrough
    └── kaarigar-api.postman_collection.json
```

---

## Prerequisites

- **Node.js** v20+ (tested on Node v24) & npm
- **Flutter** 3.x & Dart 3.x (tested on Flutter 3.47.4 / Dart 3.13.3)
- **PostgreSQL** (either system PostgreSQL, Neon/Supabase, or Prisma's built-in local Postgres via `npm run db:local`)

---

## 1. Backend Setup (`kaarigar-api`)

```powershell
cd kaarigar-api
npm install
copy .env.example .env
```

Edit `kaarigar-api/.env` with your `DATABASE_URL`, `JWT_SECRET`, `ADMIN_PASSWORD`, and `DEMO_USER_PASSWORD`.

**Option A — Prisma built-in local PostgreSQL (no system Postgres install required):**
```powershell
# Terminal 1 (keep running)
cd kaarigar-api
npm run db:local
```
Set `DATABASE_URL` in `.env` to:
```env
DATABASE_URL="postgres://postgres:postgres@localhost:51214/template1?sslmode=disable&pgbouncer=true&connection_limit=1"
```

**Option B — Standard PostgreSQL:**
Set `DATABASE_URL="postgresql://postgres:postgres@localhost:5432/kaarigar?schema=public"` in `.env`.

**Migrate, seed, and start the API:**
```powershell
# Terminal 2
cd kaarigar-api
npm run db:migrate
npm run db:seed
npm run dev
```

Verify the API is live: open `http://localhost:5000/health` → `{ "success": true, "data": { "status": "ok", "database": "connected" } }`.

---

## 2. Flutter App Setup (`kaarigar-app`)

```powershell
cd kaarigar-app
flutter pub get
```

**Run on Chrome (works immediately without Android SDK):**
```powershell
flutter run -d chrome
```

**Run on an Android Emulator (connects automatically to `http://10.0.2.2:5000`):**
```powershell
flutter run
```

**Run on a physical Android phone over Wi-Fi** (pass your PC's LAN IP):
```powershell
flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:5000
```

**Open the hidden Design System Gallery directly:**
```powershell
flutter run -d chrome --dart-define=INITIAL_ROUTE=/__design-gallery
```
*(Or long-press the Kaarigar brand logo on the Login screen.)*

---

## 3. Seeded Demo Accounts

Passwords are defined in `kaarigar-api/.env` (`ADMIN_PASSWORD` / `DEMO_USER_PASSWORD`).

| Role | Email | Notes |
| --- | --- | --- |
| **Admin** | `admin@kaarigar.pk` | Full dashboard, worker verification & complaint resolution |
| **Customer** | `areeba.khan@demo.kaarigar.pk` | Browse, filter, book, review, file complaints |
| **Customer** | `bilal.ahmed@demo.kaarigar.pk` | Demo customer 2 |
| **Customer** | `zainab.tariq@demo.kaarigar.pk` | Demo customer 3 |
| **Verified Worker** | `imran.electrician@demo.kaarigar.pk` | Electrician · G-10 · Rs. 1,500 |
| **Verified Worker** | `tariq.plumber@demo.kaarigar.pk` | Plumber · F-8 · Rs. 1,400 |
| **Verified Worker** | `kamran.carpenter@demo.kaarigar.pk` | Carpenter · Saddar · Rs. 1,800 |
| **Verified Worker** | `nadeem.painter@demo.kaarigar.pk` | Painter · Bahria Town · Rs. 1,600 |
| **Pending Worker** | `salman.electrician@demo.kaarigar.pk` | Electrician · Satellite Town · Unverified (pending) |
| **Pending Worker** | `waqas.plumber@demo.kaarigar.pk` | Plumber · DHA · Unverified (pending) |

---

## 4. Verification & Automated Tests

```powershell
cd kaarigar-app
flutter analyze
flutter test
```

- `flutter analyze`: **0 issues**
- `flutter test`: **31/31 tests passing** (auth, validators, models, worker wizard/verification, CNIC OCR parser & Admin OCR view, voice agent STT/TTS/pre-fill, admin review/403, customer discovery/booking, worker jobs, reviews/complaints, offline resilience, dark mode, small screen + large font)
- Full API & Proposal Section 11 test report: [docs/TEST_CASES.md](docs/TEST_CASES.md)

---

## 5. Intelligent Features (Phase 9a & 9b)

- **CNIC OCR Verification (`google_mlkit_text_recognition`)**:
  - `MlKitIdScannerService` ([id_scanner_service.dart](kaarigar-app/lib/services/id_scanner_service.dart)) runs on-device ML Kit text recognition via camera or gallery capture on `VerificationFormScreen`.
  - Extracts Pakistani **5-7-1 CNIC numbers** (`XXXXX-XXXXXXX-X`) and holder names with High/Medium/Low confidence hints, lets the worker edit both fields freely, stores the image as `documentUrl`, and saves raw `extractedText` so the Admin review screen displays the OCR text beside the uploaded CNIC photo with a **CNIC Match** indicator.
- **Bilingual Voice Booking Agent (`speech_to_text`, `flutter_tts`, `POST /agent/parse`)**:
  - Floating mic button (**Voice Book**) on Customer Home supports **English (`en-US`)** and **Urdu (`ur-PK`)** speech capture.
  - Sends transcripts to the server-only endpoint `POST /agent/parse` (configure `GEMINI_API_KEY` or `OPENAI_API_KEY` in `kaarigar-api/.env` — API keys never touch the mobile app; falls back cleanly to bilingual parsing when unset).
  - Handles microphone permission denial (with typed fallback input) and low-confidence parses gracefully, pre-fills Customer Home search results or `BookingFormScreen`, and speaks confirmation via `flutter_tts`.
