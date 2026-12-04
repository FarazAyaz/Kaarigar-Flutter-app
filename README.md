# Kaarigar — Verified Home Services Marketplace (Islamabad & Rawalpindi)

**Air University · Mobile Computing Semester Project (v3)**

Kaarigar connects households across **Islamabad & Rawalpindi** (`G-10`, `G-11`, `G-9`, `F-8`, `F-10`, `I-8`, `Saddar`, `Satellite Town`, `Bahria Town`, `DHA`) with admin-verified **Electricians, Plumbers, AC Technicians, Carpenters, Mechanics, and Painters**. Every record is stored live in PostgreSQL via a role-protected Express REST API, backed by server-side Gemini AI with deterministic bilingual fallbacks.

---

## Tech Stack (Proposal Tech Lock)

| Layer | Technology |
| --- | --- |
| **Mobile App (`kaarigar-app/`)** | Flutter + Dart, `provider`, `http`, built-in `Navigator` (named routes `AppRouter`/`AppRoutes`), `flutter_secure_storage`, `google_fonts` (Plus Jakarta Sans + Noto Nastaliq Urdu RTL), `image_picker`, `record`, `audioplayers`, `permission_handler`, `flutter_tts`, `speech_to_text`, `google_mlkit_text_recognition` (CNIC OCR), `shimmer`, `intl`, `url_launcher` |
| **Backend API (`kaarigar-api/`)** | Node.js, Express 5, Prisma ORM, PostgreSQL, JWT (`7d`), `bcrypt`, `zod`, `multer`, `helmet`, `express-rate-limit`, `cors`, `morgan` |
| **Server-Side AI** | Google Gemini REST API (`GEMINI_API_KEY` on server only) + `AiCache` PostgreSQL caching + grounded PKR fair-price clamping + deterministic EN/Urdu fallback (`"source": "ai" \| "fallback"`) |
| **Real-Time Updates** | HTTP polling via `PollingService` (3–5s while foregrounded, pauses when backgrounded, exponential backoff — no Socket.IO/WebSockets) |

---

## Quick Start

### 1. Backend API (`kaarigar-api/`)

```powershell
cd kaarigar-api
npm install
copy .env.example .env
```

Add your optional free Gemini key in `kaarigar-api/.env` (`GEMINI_API_KEY=...` from https://aistudio.google.com/app/apikey). Without a key, every AI endpoint still works cleanly via deterministic bilingual fallback.

**Terminal 1 — Start local Prisma PostgreSQL (or use your own Postgres on port 5432):**
```powershell
cd kaarigar-api
npm run db:local
```

**Terminal 2 — Apply migrations, seed 12 workers across all 6 trades, and start the server:**
```powershell
cd kaarigar-api
npx prisma migrate deploy
npx prisma generate
npm run db:seed
npm run dev
```

Verify health: `http://localhost:5000/health` → `{ "success": true, "data": { "status": "ok", "database": "connected" } }`.

### 2. Flutter App (`kaarigar-app/`)

```powershell
cd kaarigar-app
flutter pub get
```

- **Android Emulator** (auto-targets `http://10.0.2.2:5000`):
  ```powershell
  flutter run
  ```
- **Chrome / Web** (great for testing Responsive Admin Console at `>= 900px` width):
  ```powershell
  flutter run -d chrome
  ```
- **Physical Android Device on LAN**:
  ```powershell
  flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:5000
  ```

---

## Running Tests & Static Analysis

```powershell
# Backend integration & unit tests (with API server running on localhost:5000)
cd kaarigar-api
node --test tests/phase*.test.js

# Flutter static analysis & widget/unit tests
cd kaarigar-app
flutter analyze
flutter test
```

---

## Documentation Index

- [docs/API.md](docs/API.md) — Complete REST API specification (v1–v3)
- [docs/SCHEMA.md](docs/SCHEMA.md) — PostgreSQL & Prisma schema documentation
- [docs/AI.md](docs/AI.md) — Server-side Gemini AI, `AiCache`, fair-price clamping & fallback
- [docs/DESIGN_DIFF.md](docs/DESIGN_DIFF.md) — Screen-by-screen design mapping (`M1`–`M8`, `CM1`–`CM8`, `W1`–`W9`, `WM1`–`WM6`, `A1`–`A5`)
- [docs/TEST_CASES.md](docs/TEST_CASES.md) — Proposal Section 11 + v3 verified test results
- [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md) — 10-minute end-to-end presentation walkthrough
- [docs/PROGRESS.md](docs/PROGRESS.md) — Phase 1–9 engineering progress log
