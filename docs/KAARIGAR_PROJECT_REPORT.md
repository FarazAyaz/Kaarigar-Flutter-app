# KAARIGAR — Smart Home Services Marketplace

**University Project Report**

| Field | Details |
|---|---|
| **Project Title** | Kaarigar — Smart Home Services Marketplace |
| **Institution / Course** | Air University — Mobile Computing Project |
| **Target Region** | Islamabad & Rawalpindi, Pakistan |
| **Repository** | `github.com/FarazAyaz/Kaarigar-Flutter-app` (commit `dce8485`) |
| **Date** | December 2026 |
| **Version** | `1.0.0+1` |

---

## 1. Title Page and Team Information

Kaarigar connects households and businesses in Pakistan with verified skilled home-service workers across six trades: **Electrician**, **Plumber**, **AC Technician**, **Carpenter**, **Mechanic**, and **Painter**.

### Team Members

| Member | Roll Number | Responsibility |
|---|---|---|
| Faraz Ayaz Khan | 2501320 | Team Leader & Backend Developer |
| Umair Ahmed Farooqi | 2501377 | Frontend Developer |
| Armad Ayaz | 2501341 | AI Integrations Developer |
| Sufian | 2501392 | Database Developer |

### Table of Contents

1. Title Page and Team Information
2. Abstract
3. Introduction
4. Problem Statement
5. Project Objectives
6. Proposed System and Main Features
7. Functional and Non-Functional Requirements
8. System Architecture
9. Four Modules and Team Responsibilities
10. Database Design and ER Diagram
11. Important API Endpoints
12. AI and Intelligent Features
13. Main Application Workflows
14. Authentication and Security
15. Testing and Results
16. Deployment Architecture
17. Application Screenshots
18. Conclusion

---

## 2. Abstract

Finding trustworthy and fairly priced home-service technicians in Pakistani cities often relies on word-of-mouth referrals, phone directories, or unverified listings. **Kaarigar** is a cross-platform mobile application and REST API backend built to make hiring home-service professionals simple, transparent, and safer. The system is developed using **Flutter and Dart** (with **Provider** for state management) on the client side, **Node.js and Express.js 5** on the server side, and **PostgreSQL with Prisma ORM v6** for persistent data storage.

Kaarigar supports **guest browsing**, three authenticated roles (**Customer**, **Worker**, and **Admin**), **English and Urdu (RTL)** localization, **CNIC verification with OCR assistance**, a structured **booking lifecycle with a 4-digit start code**, **polling-based chat and price offers**, **reviews and complaints**, and practical **rule-based intelligent features** (Kaarigar Buddy chatbot, voice booking assistant, problem diagnosis, fair price estimation, and review analysis) with optional external LLM hooks. All core workflows operate without paid third-party AI API keys. The backend is configured for cloud deployment on **Railway** with managed PostgreSQL and persistent upload volumes.

---

## 3. Introduction

Daily household maintenance—such as electrical faults, plumbing leaks, AC servicing, carpentry, vehicle repair, and painting—requires timely access to skilled technicians. In Islamabad and Rawalpindi, both customers and technicians face friction: customers lack verified identity records and transparent pricing, while skilled workers—many of whom prefer speaking Urdu over typing English—struggle to build a digital reputation.

Kaarigar addresses this gap through a unified mobile marketplace. New users can open the app immediately as **guests** to browse services and public worker profiles before signing in to book. Workers create profiles via a guided wizard or voice onboarding and submit CNIC documents for manual admin approval. Administrators monitor platform activity, review private CNIC submissions, moderate flagged reviews, and resolve customer complaints.

---

## 4. Problem Statement

Current informal hiring practices for home services create four practical challenges:

1. **Lack of Trust and Verification:** Customers rarely have a structured way to check whether a worker's identity has been reviewed before inviting them home.
2. **Unclear Pricing and Double-Booking:** Without baseline price guidance or availability tracking, customers face unpredictable quotes and workers risk overlapping jobs.
3. **Language and Literacy Barriers:** Many Pakistani technicians and everyday users are far more comfortable using Urdu or voice input than English-only mobile forms.
4. **Fragmented Communication and Accountability:** Informal phone calls leave no written record of agreed prices, job progress, verified customer reviews, or complaint resolution.

---

## 5. Project Objectives

- Build a clean, responsive Flutter mobile application supporting **Guest**, **Customer**, **Worker**, and **Admin** workflows in **English and Urdu (RTL)**.
- Provide a secure **Node.js + Express 5 REST API** with **JWT authentication**, **bcrypt password hashing**, **Zod input validation**, and strict **role-based access control (RBAC)**.
- Design a normalized **PostgreSQL** database using **Prisma ORM** with migrations, indexes, and relational constraints.
- Implement a **CNIC verification workflow** using on-device/server OCR and private document storage (with manual admin review).
- Enforce a reliable **booking lifecycle** preventing double-booking and unauthorized job starts via a customer-only 4-digit start code.
- Deliver honest, working **intelligent features** (CNIC OCR, Kaarigar Buddy chatbot, voice booking, diagnosis, fair price estimation, and review analysis) that run reliably on rule-based logic and real database records even when external LLM keys are not configured.
- Prepare the backend and Android release APK for **Railway cloud deployment** accessible over any internet connection.

---

## 6. Proposed System and Main Features

### Technology Stack (Verified from Project Files)

| Layer | Technology / Package | Source File |
|---|---|---|
| **Mobile App** | Flutter, Dart (`sdk: ^3.13.3`), `provider: ^6.1.5+1`, `http: ^1.6.0` | `kaarigar-app/pubspec.yaml` |
| **Secure Storage & UI** | `flutter_secure_storage`, `google_fonts`, `flutter_svg`, `shimmer`, `intl` | `kaarigar-app/pubspec.yaml` |
| **Device AI / Media** | `google_mlkit_text_recognition`, `speech_to_text`, `flutter_tts`, `image_picker`, `record`, `audioplayers`, `permission_handler` | `kaarigar-app/pubspec.yaml` |
| **Backend Runtime** | Node.js (`v24.21.0` verified locally), Express `^5.3.0` | `kaarigar-api/package.json` |
| **Database & ORM** | PostgreSQL, `@prisma/client: ^6.19.3`, `prisma: ^6.19.3` | `kaarigar-api/package.json` |
| **Auth & Security** | `jsonwebtoken: ^9.0.3`, `bcrypt: ^6.0.0`, `helmet: ^8.3.0`, `cors: ^2.8.6`, `express-rate-limit: ^8.7.5`, `zod: ^4.6.7` | `kaarigar-api/package.json` |
| **Uploads & Server OCR** | `multer: ^2.5.0`, `tesseract.js: ^7.0.0`, `morgan: ^1.12.1` | `kaarigar-api/package.json` |
| **Communication** | HTTP / REST / JSON + incremental HTTP polling (`PollingService`) | No Socket.IO / no GraphQL |
| **Deployment** | Railway (backend + managed PostgreSQL + persistent volumes), Android APK | `app_constants.dart`, `upload.js` |

### Core Features by User Role

- **Guest (Unauthenticated):** Opens directly on the public Customer Home screen; browses all 6 categories; searches/filters public verified workers; views public profiles, ratings, and reviews; uses **Kaarigar Buddy**; toggles language/theme; runs Server Connection Diagnostics. Tapping **Book Now** saves the chosen worker and opens a friendly Sign In / Create Account prompt.
- **Customer:** Registers/logs in (auto-resuming pending bookings); requests services; tracks live booking states (`pending` -> `accepted` -> `on_the_way` -> `in_progress` -> `completed`); shares the 4-digit start code; chats via text or voice notes; responds to price offers; submits one verified 1–5 star review per completed booking; files complaints; accesses AI Diagnosis, Fair Price Estimation, Marketplace Assistant, Kaarigar Buddy, and Voice Booking.
- **Worker:** Registers and builds a profile via a 3-step wizard or voice onboarding; scans/uploads CNIC front and back images for verification; toggles availability (only after admin approval); accepts or declines incoming jobs; updates job progress and enters the 4-digit start code; submits completion photos; communicates in booking chat; views received reviews and AI review summaries.
- **Admin:** Views platform statistics, weekly overview, and trust metrics; reviews private CNIC images and extracted fields to approve or reject workers with remarks; suspends/unsuspends workers; monitors all bookings; moderates flagged reviews; resolves or dismisses customer complaints; inspects platform-wide AI review insights.

---

## 7. Functional and Non-Functional Requirements

### Functional Requirements

| ID | Requirement | Status |
|---|---|---|
| **FR-01** | Users can browse public services and worker listings without signing in. | Implemented |
| **FR-02** | Users can register as `customer` or `worker` (never `admin`) and log in with email and password. | Implemented |
| **FR-03** | Guest booking attempts prompt login/registration and automatically resume the chosen worker's booking form. | Implemented |
| **FR-04** | Workers can create/edit profiles and upload front/back CNIC images for admin verification. | Implemented |
| **FR-05** | Only verified, available workers can be booked; concurrent active jobs for the same worker are blocked (`409 WORKER_BUSY`). | Implemented |
| **FR-06** | Bookings follow validated state transitions with a 4-digit start code before `in_progress`. | Implemented |
| **FR-07** | Customers and workers can exchange text/voice messages and price offers within a booking. | Implemented (chat-based offers; dashboard inline counter-offer partial) |
| **FR-08** | Customers can submit at most one review per `completed` booking; early reviews are rejected. | Implemented |
| **FR-09** | Customers can submit and track complaints; admins can resolve or dismiss them with remarks. | Implemented |
| **FR-10** | Users can switch between English and Urdu (RTL) and Light/Dark themes. | Implemented |
| **FR-11** | Intelligent features (OCR, Kaarigar Buddy, Voice Booking, Diagnosis, Fair Price, Review Analysis) return grounded outputs without requiring external API keys. | Implemented |

### Non-Functional Requirements

- **Security:** Passwords hashed with bcrypt (12 salt rounds); JWT expiry set to 7 days; `passwordHash` never returned in API responses; private CNIC documents stored outside `/uploads`; Helmet security headers and four-tier rate limiting enabled.
- **Usability & Accessibility:** Beginner-friendly UI, bilingual English/Urdu with RTL directionality, large-font and small-screen layout support, voice input/output for non-English users.
- **Reliability:** Graceful offline handling in Flutter (`ApiClient` converts network/timeout errors into user-friendly messages with retry actions); built-in `ServerDiagnosticsScreen` accessible from the Login screen and Profile; deterministic AI fallbacks when LLM APIs are absent or unreachable.
- **Maintainability:** Clear layered folder structure (`routes -> controllers -> services -> validators -> middleware -> utils` on backend; `core` + feature-sliced `screens/widgets/providers/models/repositories` on Flutter).
- **Performance:** Database indexes on frequently queried columns (`category`, `area`, `isVerified`, `status`, `(bookingId, createdAt)`), paginated worker listings, and SHA-256 keyed `AiCache` table (24-hour TTL) for diagnosis responses.

---

## 8. System Architecture

Kaarigar uses a **three-tier client-server architecture** separating presentation, business logic, and data storage. On the client, **126 Dart files** are organized around **10 `ChangeNotifier` providers** and **27 screens**. The app communicates with the Express 5 server through a single `ApiClient` over HTTP/REST using JSON and Bearer JWT tokens. On the server, **12 route modules** expose **65 endpoints** backed by **26 service modules** and Prisma ORM v6.

<!-- DIAGRAM:1:START -->
```mermaid
flowchart LR
    subgraph Client["Client Layer (Flutter Mobile App)"]
        UI["Screens and Widgets (Customer, Worker, Admin, Guest)"]
        PR["Provider State Management (10 Providers)"]
        LOC["Localization (English & Urdu RTL)"]
        SEC["flutter_secure_storage (JWT Token)"]
        DEV["Device Features (ML Kit OCR, STT, TTS, Camera)"]
    end

    subgraph Server["Backend Layer (Node.js + Express 5 API)"]
        MW["Middleware (trust proxy, Helmet, CORS, Rate Limiter, Zod, JWT Auth)"]
        RT["12 REST Route Modules (65 Endpoints)"]
        SV["Services (Auth, Worker, Booking, Chat, Admin, Verification)"]
        AI["AI & Agent Services (Tesseract OCR, Guest Buddy, Rule-Based + Optional LLM)"]
    end

    subgraph Data["Data & Storage Layer"]
        ORM["Prisma ORM v6"]
        DB[("PostgreSQL Database (10 Models, 12 Enums)")]
        PUB["Public Uploads (UPLOADS_DIR: photos, voice)"]
        PRIV["Private Uploads (PRIVATE_UPLOADS_DIR: CNIC)"]
    end

    UI --> PR
    UI --> LOC
    PR --> SEC
    UI --> DEV
    PR -- "HTTP / REST / JSON (Bearer JWT)" --> MW
    MW --> RT
    RT --> SV
    RT --> AI
    SV --> ORM
    AI --> ORM
    ORM --> DB
    SV --> PUB
    SV --> PRIV
    AI --> PRIV
```
<!-- DIAGRAM:1:END -->

*Figure 1 — Overall System Architecture: The Flutter client connects over HTTP/REST/JSON to the Express 5 backend, which enforces security middleware, runs business and AI services, and persists data in PostgreSQL and separated upload directories.*

---

## 9. Four Modules and Team Responsibilities

### Module 1: Backend Development — Faraz Ayaz Khan (2501320)
- Built the **Node.js and Express.js 5** server (`kaarigar-api/src/app.js`, `src/server.js`).
- Implemented **65 REST API endpoints** across 12 route files with Zod request validation.
- Built **JWT authentication**, **bcrypt password hashing**, and **role-based access middleware** (`src/middleware/auth.js`).
- Implemented booking lifecycle transitions, double-booking prevention, 4-digit start-code verification, polling chat, reviews, complaints, and admin management services.
- Configured production readiness for **Railway** (`trust proxy`, `UPLOADS_DIR` / `PRIVATE_UPLOADS_DIR`, `postinstall: prisma generate`, and safe production error logging).

### Module 2: Frontend Development — Umair Ahmed Farooqi (2501377)
- Developed the **Flutter and Dart** mobile app (`kaarigar-app/lib/`, 126 Dart files, 27 screens).
- Designed **Guest**, **Customer**, **Worker**, and **Admin** interfaces with a unified design system (Light and Dark themes, shimmer loaders, empty/error states).
- Managed application state with **10 Provider classes** (`AuthProvider`, `CustomerProvider`, `WorkerProvider`, `BookingProvider`, `ChatProvider`, `FeedbackProvider`, `AdminProvider`, `VoiceAgentProvider`, `LocaleProvider`, `ThemeProvider`).
- Integrated REST APIs via `ApiClient`, `flutter_secure_storage`, `--dart-define=API_BASE_URL` build configuration, and `ServerDiagnosticsScreen`.
- Implemented **English and Urdu (RTL)** localization and the Guest Mode booking authentication gate.

### Module 3: AI Integrations — Armad Ayaz (2501341)
- Built **CNIC OCR** (`id_scanner_service.dart` / ML Kit on-device + `cnicOcr.service.js` / Tesseract.js on backend).
- Built the public **Kaarigar Buddy chatbot** (`KaarigarBuddyScreen`, custom vector `KaarigarBuddyIcon`, and rule-based `guestBuddy.js`).
- Built **Voice Booking** and **AI Marketplace Assistant** using `speech_to_text`, `flutter_tts`, `VoiceAgentProvider`, and modular backend agent services (`src/services/agent/*`).
- Built **AI Diagnosis** (`diagnosisEngine.js`, `aiService.js`), **Smart Fair Price Estimation** (`priceEstimator.service.js`), **AI Review Analysis** (`reviewAnalysis.service.js`), and **Worker Voice Onboarding**.
- Implemented optional **Gemini** and **OpenAI** REST adapters (`geminiProvider.js`, `openaiProvider.js`) with transparent rule-based fallbacks so every feature works without requiring paid keys (see Section 12).

### Module 4: Database Development — Sufian (2501392)
- Designed the relational **PostgreSQL** schema in `kaarigar-api/prisma/schema.prisma`.
- Defined **10 models**, **12 enums**, primary/foreign keys, unique constraints, cascade/set-null delete rules, and query performance indexes.
- Managed **6 incremental Prisma migrations** under `kaarigar-api/prisma/migrations/` from initial schema to CNIC back-image and structured OCR fields.
- Handled ER diagram documentation (`docs/SCHEMA.md`), database seeding, and verified SQL backup export (566 rows across 11 tables including `_prisma_migrations`) for cloud migration.

<!-- DIAGRAM:13:START -->
```mermaid
flowchart TB
    subgraph M2["Module 2: Frontend — Umair Ahmed Farooqi (2501377)"]
        F1["Flutter & Dart (126 Files, 27 Screens)"]
        F2["10 Provider State Managers"]
        F3["Customer, Worker, Admin & Guest UI"]
        F4["English & Urdu RTL Localization"]
    end

    subgraph M1["Module 1: Backend — Faraz Ayaz Khan (2501320)"]
        B1["Node.js & Express 5 (65 Endpoints)"]
        B2["JWT Auth, bcrypt & Role Checks"]
        B3["Booking, Chat, Verification & Admin Logic"]
        B4["Security & Railway Deployment Setup"]
    end

    subgraph M3["Module 3: AI Integrations — Armad Ayaz (2501341)"]
        A1["CNIC OCR (ML Kit + Tesseract.js)"]
        A2["Kaarigar Buddy Chatbot (Rule-Based)"]
        A3["Voice Booking & Assistant (STT / TTS)"]
        A4["AI Diagnosis, Fair Price & Review Analysis"]
    end

    subgraph M4["Module 4: Database — Sufian (2501392)"]
        D1["PostgreSQL + Prisma ORM v6"]
        D2["10 Models, 12 Enums & Indexes"]
        D3["6 Schema Migrations & ER Design"]
        D4["Backup, Export & Data Integrity"]
    end

    M2 -- "HTTP / REST / JSON + JWT" --> M1
    M2 -- "On-Device OCR, STT & TTS" --> M3
    M1 -- "Calls AI & Agent Services" --> M3
    M1 -- "Prisma Queries & Transactions" --> M4
    M3 -- "Reads Workers/Reviews & Writes AiCache" --> M4
```
<!-- DIAGRAM:13:END -->

*Figure 2 (Mandatory Diagram 13) — Four-Module Team Architecture: How the Frontend, Backend, AI Integrations, and Database modules connect to deliver the full Kaarigar system.*

---

## 10. Database Design and ER Diagram

The database is modeled in `kaarigar-api/prisma/schema.prisma` using PostgreSQL and Prisma Client v6. It contains **10 application tables** (plus Prisma's `_prisma_migrations` history table) and **12 enums**: `Role`, `Category`, `BookingStatus`, `Urgency`, `DeclineReason`, `OfferStatus`, `MessageType`, `FlagType`, `FlagSeverity`, `FlagStatus`, `VerificationStatus`, and `ComplaintStatus`.

### Application Tables Summary

| Prisma Model | PostgreSQL Table | Purpose | Key Constraints / Relations |
|---|---|---|---|
| `User` | `users` | All accounts (`customer`, `worker`, `admin`) | `email` unique; stores `password_hash` (never exposed) |
| `WorkerProfile` | `worker_profiles` | Trade, skills, rate, city/area, verification, availability, trust score | 1:1 with `User` (`user_id` unique); composite index `(category, area, is_verified)` |
| `VerificationRequest` | `verification_requests` | Worker CNIC submission, OCR JSON, private file refs, admin decision | N:1 with `WorkerProfile`; indexed on `(worker_id, status)` |
| `Booking` | `bookings` | Service requests, timestamps, pricing, 4-digit start code, AI diagnosis JSON | N:1 with `User` (customer) & `WorkerProfile`; indexed on status & expiry |
| `PriceOffer` | `price_offers` | Proposed PKR price offers linked to a booking | N:1 with `Booking`; enum `OfferStatus` |
| `Message` | `messages` | Booking chat text, optional translation, voice `audio_url`, linked offer | N:1 with `Booking` & `User`; optional N:1 with `PriceOffer` |
| `Review` | `reviews` | 1–5 star ratings, aspect ratings, comment, sentiment tag | 1:1 with `Booking` (`booking_id` unique — prevents duplicates) |
| `ReviewFlag` | `review_flags` | Moderation flags (fake review, abusive voice, high price) | Optional N:1 to `Review`, `Booking`, `WorkerProfile`, `User` (admin) |
| `Complaint` | `complaints` | Customer complaints and admin remarks | N:1 with `User` (customer) & `WorkerProfile` |
| `AiCache` | `ai_cache` | Cached JSON responses for AI features with expiry | Standalone; SHA-256 `key` PK; indexed on `feature`, `expires_at` |

### Schema Migrations (`kaarigar-api/prisma/migrations/`)

1. `20261203163754_init` — Initial core tables and enums.
2. `20261204003900_add_verification_extracted_text` — OCR raw text column on verifications.
3. `20261204012500_add_booking_decline_reason` — Worker decline reason support.
4. `20261205005500_v3_core_schema` — Full v3 marketplace schema (chat, offers, flags, AI cache, start codes).
5. `20261216005500_add_worker_city_and_working_hours` — Worker city and working hours fields.
6. `20261216011500_add_cnic_back_and_extracted_fields` — CNIC back-image URL and structured OCR JSON.

<!-- DIAGRAM:11:START -->
```mermaid
erDiagram
    User ||--o| WorkerProfile : "has optional"
    User ||--o{ Booking : "places as customer"
    User ||--o{ Review : "writes"
    User ||--o{ Complaint : "files"
    User ||--o{ Message : "sends"
    User ||--o{ ReviewFlag : "resolves as admin"

    WorkerProfile ||--o{ VerificationRequest : "submits"
    WorkerProfile ||--o{ Booking : "receives"
    WorkerProfile ||--o{ Review : "receives"
    WorkerProfile ||--o{ Complaint : "subject of"
    WorkerProfile ||--o{ ReviewFlag : "flagged on"

    Booking ||--o| Review : "has at most one"
    Booking ||--o{ PriceOffer : "contains"
    Booking ||--o{ Message : "has chat thread"
    Booking ||--o{ ReviewFlag : "referenced by"

    PriceOffer ||--o{ Message : "linked to optional"
    Review ||--o{ ReviewFlag : "referenced by"

    User {
        uuid id PK
        string name
        string email UK
        string phone
        string password_hash
        Role role
        string language_pref
        datetime created_at
    }

    WorkerProfile {
        uuid id PK
        uuid user_id FK,UK
        Category category
        string_list skills
        int rate
        string city
        string area
        boolean is_verified
        boolean is_available
        boolean is_suspended
        int trust_score
    }

    VerificationRequest {
        uuid id PK
        uuid worker_id FK
        string identity_details
        json extracted_fields
        string document_url
        string back_document_url
        VerificationStatus status
        string admin_remark
    }

    Booking {
        uuid id PK
        uuid customer_id FK
        uuid worker_id FK
        Category category
        string address
        datetime scheduled_date
        BookingStatus status
        int agreed_price
        string start_code
        json ai_diagnosis
    }

    PriceOffer {
        uuid id PK
        uuid booking_id FK
        Role proposed_by_role
        int amount
        OfferStatus status
    }

    Message {
        uuid id PK
        uuid booking_id FK
        uuid sender_id FK
        MessageType type
        string body
        string translated_body
        string audio_url
        uuid offer_id FK
    }

    Review {
        uuid id PK
        uuid booking_id FK,UK
        uuid customer_id FK
        uuid worker_id FK
        int rating
        string comment
        string ai_sentiment
        boolean is_hidden
    }

    ReviewFlag {
        uuid id PK
        uuid review_id FK
        uuid booking_id FK
        uuid worker_id FK
        FlagType type
        FlagSeverity severity
        FlagStatus status
        uuid admin_id FK
    }

    Complaint {
        uuid id PK
        uuid customer_id FK
        uuid worker_id FK
        string description
        ComplaintStatus status
        string admin_remark
    }

    AiCache {
        string key PK
        string feature
        json payload
        datetime expires_at
    }
```
<!-- DIAGRAM:11:END -->

*Figure 3 (Mandatory Diagram 11) — Database Entity-Relationship (ER) Diagram matching the 10 actual Prisma models and their foreign-key relationships (`skills` is stored as PostgreSQL `text[]`).*

---

## 11. Important API Endpoints

All routes are mounted in `kaarigar-api/src/routes/index.js` (**65 route handlers** across **12 modules**). Key endpoints are listed below.

| Module | Method & Path | Access | Purpose |
|---|---|---|---|
| **Health** | `GET /health` | Public | Returns API status and PostgreSQL connectivity check |
| **Auth** | `POST /auth/register`, `POST /auth/login` | Public (25/15m) | Register customer/worker or authenticate; returns 7-day JWT |
| **Auth** | `GET /auth/me`, `POST /auth/logout` | Any JWT | Restore current user profile or log out |
| **Workers** | `GET /workers`, `GET /workers/:id`, `GET /workers/:id/review-summary` | Public | Search/filter workers, view profile and public review summary |
| **Workers** | `GET/PUT /workers/me/profile`, `POST /workers/me/photos`, `PATCH /workers/me/availability` | Worker | Manage worker profile, photos, and online availability |
| **Verification** | `POST /verification/scan-cnic`, `POST /verification`, `GET /verification/me` | Worker | Run Tesseract.js OCR, submit private CNIC docs, check status |
| **Verification** | `GET /verification/documents/:filename` | Owning Worker / Admin | Stream private CNIC image from `PRIVATE_UPLOADS_DIR` |
| **Bookings** | `POST /bookings`, `GET /bookings/me`, `PATCH /bookings/:id/cancel` | Customer | Create booking, view own bookings, cancel booking |
| **Bookings** | `GET /bookings/incoming`, `PATCH /:id/accept`, `PATCH /:id/decline`, `PATCH /:id/on-the-way`, `POST /:id/start`, `PATCH /:id/complete` | Worker | Manage incoming requests, verify 4-digit start code, complete job |
| **Bookings** | `GET /bookings/:id` | Participant / Admin | Inspect full booking details (start code hidden from worker) |
| **Offers & Chat** | `POST /bookings/:id/offers`, `PATCH /offers/:id` | Customer / Worker | Create and accept/reject PKR price offers |
| **Offers & Chat** | `GET /bookings/:id/messages`, `POST /bookings/:id/messages`, `PATCH /bookings/:id/messages/read`, `GET /messages/threads` | Participant (GET allows admin) | Poll chat messages (`?after=`), send text/voice note, mark read |
| **Reviews** | `POST /reviews` | Customer | Submit 1–5 star review on a `completed` booking (once per booking) |
| **Reviews** | `GET /reviews/worker/me` | Worker | Fetch received reviews and rating breakdown |
| **Complaints** | `POST /complaints`, `GET /complaints/me` | Customer | File and track complaints |
| **Agent** | `POST /agent/guest` | Public (60/15m) | Public rule-based Kaarigar Buddy chatbot |
| **Agent** | `POST /agent/parse`, `POST /agent/confirm`, `POST /agent/reset` | Any JWT (60/15m) | Multi-turn Voice Booking & Marketplace Assistant |
| **AI** | `POST /ai/diagnose`, `POST /ai/estimate-price` | Customer / Admin | Problem diagnosis and PKR fair price estimation |
| **AI** | `POST /ai/worker-profile-from-voice`, `POST /ai/worker-job-line` | Worker / Any JWT | Voice profile extraction and worker job brief |
| **AI** | `POST /ai/transcribe`, `POST /ai/translate` | Any JWT | Audio transcription and EN/UR translation |
| **AI** | `POST /ai/reviews/analyze`, `GET /ai/reviews/worker-summary`, `GET /ai/reviews/admin-insights` | Role-scoped JWT | Sentiment and theme analysis across real reviews |
| **Admin** | `GET /admin/stats`, `/overview`, `/trust`, `/workers`, `/bookings`, `/flags`, `/verifications`, `/complaints` | Admin only | Platform monitoring and review queues |
| **Admin** | `PATCH /admin/verifications/:id`, `/workers/:id/suspend`, `/unsuspend`, `/flags/:id`, `/complaints/:id` | Admin only | Approve/reject CNIC, suspend workers, resolve flags/complaints |

---

## 12. AI and Intelligent Features

### External API Status (Verified from `kaarigar-api/.env` via `src/utils/env.js`)

- **`GEMINI_API_KEY` configured locally:** **No (`false`)** — optional REST adapter exists in `geminiProvider.js` (default model `gemini-2.0-flash`).
- **`OPENAI_API_KEY` configured locally:** **No (`false`)** — optional REST adapter exists in `openaiProvider.js` (default model `gpt-4o-mini`).
- **ElevenLabs / Vapi:** **Not integrated** (0 references across backend and Flutter code).
- **Important:** Every core intelligent feature was intentionally built to run on **on-device libraries, server-side OCR, deterministic rule-based engines, and live PostgreSQL queries** so the system functions reliably without paid external API keys.

### Feature-by-Feature Implementation Matrix

| Feature | Package / Library / File | External API? | Data Source | Step-by-Step Summary | Current Status |
|---|---|---|---|---|---|
| **CNIC OCR** | `google_mlkit_text_recognition` (Flutter), `tesseract.js` WASM (`cnicOcr.service.js`) | **No** | Uploaded image + regex rules | Capture/pick front & back -> OCR reads raw text -> regex extracts 5-7-1 CNIC, names, dates (`null` if unreadable) -> worker edits -> admin manually approves (**no NADRA API**) | **Working** (Manual approval) |
| **Kaarigar Buddy Chatbot** | `guestBuddy.js`, `KaarigarBuddyScreen`, `KaarigarBuddyIcon` | **No** | Rule-based intents + live DB (`listWorkers`) | User types or taps quick reply -> `POST /agent/guest` -> regex/keyword intent match (EN/UR/Roman UR) -> returns guide text, real public worker cards, or login/shortcut prompt | **Working** |
| **Voice Booking & Assistant** | `speech_to_text`, `flutter_tts`, `VoiceAgentProvider`, `src/services/agent/*` | **Optional** (unconfigured locally) | Rule-based parser + live DB + 30-min in-memory session | Mic captures speech -> STT -> `POST /agent/parse` -> slot extraction -> DB lookup -> `pendingAction` confirmed via `/agent/confirm` -> optional `llmPolish.js` -> TTS speaks reply | **Working** (Rule-based mode) |
| **AI Diagnosis** | `diagnosisEngine.js`, `aiService.js` | **Optional** (unconfigured locally) | Rule-based rules + `AiCache` (24h) + 40/day quota | Customer enters text/photos/audio -> check SHA-256 `AiCache` -> run LLM if configured else `buildRuleBasedDiagnosis` -> apply deterministic hazard safety override -> return causes, checks & category | **Working** (Fallback mode) |
| **Smart Fair Price Estimation** | `priceEstimator.service.js`, `fairPrice.js` | **No** | Live DB rates/bookings + configurable PKR baselines | Inspect `worker_profiles.rate` & completed bookings first -> fall back to env-configurable baselines (e.g., Electrician 1000, Plumber 900, AC 1600, Carpenter 1200, Mechanic 1100, Painter 1800 PKR) -> return min/max range & disclaimer | **Working** |
| **AI Review Analysis** | `reviewAnalysis.service.js` | **Optional** (unconfigured locally) | Live PostgreSQL `reviews` + EN/UR/Roman UR lexicon | Fetch up to 200 real reviews (min 3 for insights) -> keyword + negation sentiment classification (`Positive`/`Neutral`/`Negative`) -> theme extraction -> optional LLM summary | **Working** (Rule-based mode) |
| **Worker Voice Onboarding** | `WorkerVoiceOnboardingScreen`, `POST /ai/worker-profile-from-voice` | **Optional** (unconfigured locally) | Transcript + rule-based extractor | Worker speaks skills/experience/area -> server extracts structured profile fields -> worker edits and saves via `PUT /workers/me/profile` | **Working** (Fallback mode) |
| **Audio Transcription** | `POST /ai/transcribe`, `aiService.js` | **Optional** (Gemini / Whisper, unconfigured) | Uploaded audio (max 2 MB) | Uses Gemini inline audio or OpenAI Whisper when a key is configured; without a live key, returns a fallback/placeholder notice | **Partial** (Needs API key for audio-to-text) |
| **Chat Translation** | `POST /ai/translate`, `chat.service.js` | **Optional** (unconfigured locally) | `QUICK_TRANSLATIONS` map + optional LLM | Matches common service phrases in built-in dictionary; translates arbitrary text only when an LLM key is configured | **Partial** (Dictionary fallback) |

<!-- DIAGRAM:8:START -->
```mermaid
flowchart TD
    A["Worker Selects Camera or Gallery (Front / Back CNIC)"] --> B["Display Image Preview (Retake / Replace Option)"]
    B --> C{"Scan Path Used"}
    C -- "On-Device (Mobile)" --> D["MlKitIdScannerService (google_mlkit_text_recognition)"]
    C -- "Server-Side Upload" --> E["POST /verification/scan-cnic (Worker JWT + Rate Limit)"]
    E --> F["Save Temporarily to PRIVATE_UPLOADS_DIR/cnic_tmp"]
    F --> G["cnicOcr.service.js (tesseract.js WASM OCR)"]
    D --> H["Regex & Label Parsing (5-7-1 CNIC, Names, Dates)"]
    G --> H
    H --> I["Mask CNIC in Logs & Return null for Unreadable Fields"]
    I --> J["Worker Reviews & Edits Form Fields"]
    J --> K["Submit Verification (POST /verification)"]
    K --> L["Store extractedText, extractedFields & Private Images"]
    L --> M["Manual Admin Review (nadraVerified is always false)"]
```
<!-- DIAGRAM:8:END -->

*Figure 4 (Mandatory Diagram 8) — CNIC OCR Processing Workflow: Hybrid on-device ML Kit and server-side Tesseract.js extraction with manual worker review and admin approval.*

<!-- DIAGRAM:9:START -->
```mermaid
flowchart TD
    A["Guest or Customer Taps Kaarigar Buddy FAB"] --> B["Open KaarigarBuddyScreen (CustomPainter Mascot)"]
    B --> C["User Sends Text or Taps Quick Reply"]
    C --> D["POST /agent/guest (Public, 60 req / 15 min)"]
    D --> E["Validate Payload (guestBuddySchema)"]
    E --> F["guestBuddy.js Rule-Based Intent Matching (EN / UR / Roman UR)"]
    F --> G{"Intent Type"}
    G -- "General FAQ / Services / Help" --> H["Return Rule-Based Guide Reply (No External LLM)"]
    G -- "Find Workers" --> I["Query Public workerService.listWorkers (Verified Only)"]
    I --> J["Return Real Public Worker Cards + Reply"]
    G -- "Private Action (Book / My Bookings / Chat)" --> K{"User Signed In?"}
    K -- "No (Guest)" --> L["Return Sign In / Create Account Prompt"]
    K -- "Yes (Customer)" --> M["Show Shortcut to My Bookings / AI Assistant"]
    H --> N["Display Response (Labelled Instant Guide)"]
    J --> N
    L --> N
    M --> N
```
<!-- DIAGRAM:9:END -->

*Figure 5 (Mandatory Diagram 9) — Kaarigar Buddy Chatbot Workflow: Public, rule-based assistant backed by live public worker listings, keeping private account data locked.*

<!-- DIAGRAM:10:START -->
```mermaid
flowchart TD
    A["Authenticated User Taps Floating Mic Button"] --> B["Check Microphone Permission (permission_handler)"]
    B -- "Denied" --> C["Show Friendly Permission Message"]
    B -- "Granted" --> D["speech_to_text Captures Speech (EN / UR Locale)"]
    D --> E["Convert Spoken Audio to Transcript Text"]
    E --> F["POST /agent/parse (JWT + agentRateLimiter)"]
    F --> G["Load or Create In-Memory Session (30-min TTL, userId:sessionId)"]
    G --> H["textParser.js Extracts Intent & Slots (category, area, date, urgency)"]
    H --> I{"Missing Required Info?"}
    I -- "Yes" --> J["Ask 1 Simple Follow-Up Question"]
    I -- "No" --> K["Run Role-Scoped Flow (customerFlows / workerFlows + Prisma DB)"]
    K --> L{"Mutating Action? (Book / Cancel / Availability)"}
    L -- "Yes" --> M["Store pendingAction -> Require POST /agent/confirm"]
    L -- "No" --> N["Build Grounded Fallback Reply"]
    M --> O{"Optional Gemini/OpenAI Key Set?"}
    N --> O
    J --> O
    O -- "No (Current Default)" --> P["Return Rule-Based Reply (source: fallback)"]
    O -- "Yes [Optional]" --> Q["llmPolish.js Polishes Wording Strictly from toolContext"]
    P --> R["Display Reply & Speak Aloud via flutter_tts"]
    Q --> R
```
<!-- DIAGRAM:10:END -->

*Figure 6 (Mandatory Diagram 10) — Voice Booking Workflow: End-to-end voice capture, intent parsing, explicit confirmation for state-changing actions, and spoken TTS response.*

---

## 13. Main Application Workflows

### 13.1 Customer Registration and Login

<!-- DIAGRAM:2:START -->
```mermaid
sequenceDiagram
    actor C as Customer / Guest
    participant App as Flutter App (AuthProvider)
    participant API as Express API (/auth)
    participant DB as PostgreSQL (users)

    C->>App: Open Role Choice -> Select Customer
    Note over App: Admin role is never shown on signup
    C->>App: Enter name, email, phone (03XX-XXXXXXX), password
    App->>App: Validate fields locally (AppValidators)
    App->>API: POST /auth/register (role: customer)
    API->>API: Rate limit (25/15m) + Zod validation
    API->>DB: Check if email already exists
    alt Email exists
        API-->>App: 409 Conflict ("Email already registered")
        App-->>C: Show inline error message
    else New email
        API->>API: Hash password with bcrypt (12 rounds)
        API->>DB: INSERT into users table
        API->>API: Sign JWT (expires in 7 days)
        API-->>App: 201 Created (user without passwordHash, token)
        App->>App: Save JWT in flutter_secure_storage
        App-->>C: Navigate to Customer Home (or pending booking)
    end

    C->>App: Existing user enters email & password
    App->>API: POST /auth/login
    API->>DB: Fetch user by email
    API->>API: Compare password with bcrypt.compare
    alt Invalid credentials
        API-->>App: 401 Unauthorized ("Invalid email or password")
    else Valid credentials
        API-->>App: 200 OK (user without passwordHash, 7-day JWT)
        App->>App: Persist JWT & update AuthProvider
        App-->>C: Route to Customer Shell
    end
```
<!-- DIAGRAM:2:END -->

*Figure 7 (Mandatory Diagram 2) — Customer Registration and Login Workflow: Local and server validation, bcrypt hashing, and secure JWT persistence.*

### 13.2 Worker Registration and CNIC Verification

<!-- DIAGRAM:3:START -->
```mermaid
flowchart TD
    A["Worker Registers (role: worker)"] --> B["Complete Profile Setup (Wizard or Voice Onboarding)"]
    B --> C["PUT /workers/me/profile (category, skills, rate, city, area)"]
    C --> D{"Profile Exists?"}
    D -- "No" --> E["400 Bad Request on Verification"]
    D -- "Yes" --> F["Open Verification Form Screen"]
    F --> G["Capture/Pick CNIC Front & Back Images"]
    G --> H["Optional OCR Auto-Fill (ML Kit / Tesseract)"]
    H --> I["Worker Reviews & Edits Extracted Fields"]
    I --> J["POST /verification (multipart upload)"]
    J --> K["Store Images in PRIVATE_UPLOADS_DIR"]
    K --> L["Create VerificationRequest (status: pending)"]
    L --> M["Admin Opens Verification Queue"]
    M --> N["GET /verification/documents/:filename (JWT + Role Check)"]
    N --> O{"Manual Admin Decision (No NADRA API)"}
    O -- "Approve + Remark" --> P["Transaction: status=approved & isVerified=true"]
    O -- "Reject + Remark" --> Q["status=rejected & Admin Remark Saved"]
    Q --> F
    P --> R["Worker Visible as Verified & Can Go Available"]
```
<!-- DIAGRAM:3:END -->

*Figure 8 (Mandatory Diagram 3) — Worker Registration and CNIC Verification Workflow: Private CNIC storage and transactional admin approval.*

### 13.3 Customer Service Search and Worker Selection

<!-- DIAGRAM:4:START -->
```mermaid
flowchart TD
    A["User Opens App (Guest or Customer)"] --> B["Public Customer Home Screen"]
    B --> C["Choose 1 of 6 Categories (Electrician, Plumber, AC, Carpenter, Mechanic, Painter)"]
    B --> D["Type Search Query or Open Filter Sheet"]
    C --> E["Build Query (category, area, q, verified, availableNow, sort, page)"]
    D --> E
    E --> F["GET /workers (Public — No JWT Required)"]
    F --> G["Backend Queries Active, Non-Suspended Worker Profiles"]
    G --> H["Compute avgRating, reviewCount, Optional Distance/ETA"]
    H --> I{"Results Found?"}
    I -- "No" --> J["Display Empty State Widget"]
    I -- "Yes" --> K["Render Paginated Worker Cards (Rate, Rating, Badge)"]
    K --> L["User Taps a Worker Card"]
    L --> M["GET /workers/:id & GET /workers/:id/review-summary"]
    M --> N["Worker Detail Screen (Skills, Rate, Reviews, AI Summary)"]
    N --> O["Tap Book Now"]
```
<!-- DIAGRAM:4:END -->

*Figure 9 (Mandatory Diagram 4) — Customer Service Search and Worker Selection Workflow: Public browsing and filtering across six service trades.*

### 13.4 Complete Booking Workflow

<!-- DIAGRAM:5:START -->
```mermaid
flowchart TD
    A["Browse Worker & Open Detail Screen"] --> B["Tap Book Now"]
    B --> C{"Authenticated?"}
    C -- "No (Guest)" --> D["Show Prompt: Sign In to Continue Booking"]
    D --> E["Save Pending Booking Intent (Worker & Context)"]
    E --> F{"Sign In or Create Account?"}
    F -- "Cancel / Fail" --> G["Stay on Screen (No Booking Created)"]
    F -- "Success (Customer)" --> H["Auto-Return to Saved Worker Booking Form"]
    F -- "Worker / Admin" --> I["Block Customer-Only Booking Action"]
    C -- "Yes (Customer)" --> H
    H --> J["Enter Description, Address, Date/Time, Optional Offer"]
    J --> K["POST /bookings"]
    K --> L{"Worker Verified & Free?"}
    L -- "Busy" --> M["409 WORKER_BUSY + Suggested Alternatives"]
    L -- "Valid" --> N["Create Booking (status: pending + 4-digit startCode)"]
    N --> O["Worker Views Incoming Request"]
    O --> P{"Worker Response"}
    P -- "Decline" --> Q["status: declined (with reason)"]
    P -- "Accept" --> R["status: accepted (Worker marked busy)"]
    R --> S["on_the_way -> Verify startCode -> in_progress"]
    S --> T["PATCH /bookings/:id/complete -> status: completed"]
    T --> U["Customer May Leave 1 Review (1-5 Stars)"]
```
<!-- DIAGRAM:5:END -->

*Figure 10 (Mandatory Diagram 5) — Complete Booking Workflow: Includes the guest authentication gate, pending-booking resumption, double-booking check, and 4-digit start code.*

### 13.5 Customer and Worker Communication

<!-- DIAGRAM:6:START -->
```mermaid
sequenceDiagram
    actor C as Customer
    actor W as Worker
    participant App as Flutter ChatScreen (PollingService)
    participant API as Express API (/bookings/:id/messages & /offers)
    participant DB as PostgreSQL (messages, price_offers)

    Note over C,W: Chat requires an existing booking and valid JWT
    C->>API: POST /bookings/:id/messages (text or multipart voice note)
    API->>API: Verify caller is booking customer or worker (403 otherwise)
    API->>API: Optional EN/UR auto-translation (dictionary or optional LLM)
    API->>DB: INSERT into messages (plus optional audioUrl in UPLOADS_DIR)
    API-->>C: 201 Created

    loop Periodic Polling (No Socket.IO / WebSockets)
        App->>API: GET /bookings/:id/messages?after=timestamp
        API->>DB: Fetch new messages for bookingId
        API-->>App: Return ordered messages
    end

    W->>API: PATCH /bookings/:id/messages/read
    API->>DB: Update readAt timestamps

    Note over C,W: Price Negotiation (Inside ChatScreen via CounterPriceSheet)
    W->>API: POST /bookings/:id/offers (amount in PKR)
    API->>DB: INSERT into price_offers (status: pending)
    C->>API: PATCH /offers/:id (accept or reject)
    API->>DB: Update offer status & booking.agreedPrice if accepted
    Note over W: Partial: Inline counter-offer on Worker Incoming card is not yet added
```
<!-- DIAGRAM:6:END -->

*Figure 11 (Mandatory Diagram 6) — Customer and Worker Communication Workflow: Incremental HTTP polling for text/voice messages and chat-based price offers.*

---

## 14. Authentication and Security

| Control | Implementation Detail | File Reference |
|---|---|---|
| **Password Hashing** | `bcrypt` with `SALT_ROUNDS = 12` | `src/services/auth.service.js` |
| **Token Auth** | JWT signed with `JWT_SECRET`, default expiry `7d`, stored in `flutter_secure_storage` | `src/utils/jwt.js`, `secure_storage_service.dart` |
| **No Hash Leakage** | Explicit Prisma `USER_PUBLIC_SELECT` omits `passwordHash` | `src/middleware/auth.js` |
| **Role-Based Access** | `authorize(...roles)` restricts endpoints to `customer`, `worker`, or `admin` | `src/middleware/auth.js` |
| **Rate Limiting** | Auth: `25/15m`, API: `900/15m`, Chat: `80/5m`, AI/Agent: `60/15m` | `src/middleware/rateLimiter.js` |
| **HTTP Hardening** | `helmet`, `cors`, `app.set('trust proxy', 1)` for Railway proxy IPs | `src/app.js` |
| **Input Validation** | `zod` schemas validate request bodies and query parameters | `src/validators/*.js` |
| **File Security** | Safe UUID filenames, MIME/extension allowlists, 5 MB photo / 2 MB voice limits; CNIC stored in `PRIVATE_UPLOADS_DIR` outside `/uploads` | `src/middleware/upload.js`, `verification.routes.js` |
| **Error Handling** | Production mode (`NODE_ENV=production`) logs minimal context and hides stack traces from clients | `src/middleware/errorHandler.js` |
| **Start Code Lockout** | 4-digit start code hidden from worker; 5 failed attempts return `429 START_CODE_LOCKED` | `src/services/booking.service.js` |
| **Secret Hygiene** | `.env` excluded via `.gitignore`; AI keys checked via `env.isRealSecret`; zero keys in Flutter `lib/` | `.gitignore`, `src/utils/env.js` |
| **Chat Access Note** | `POST /messages` & `PATCH /read` are customer/worker only; `GET /messages` passes `allowAdmin: true` for moderation | `src/services/chat.service.js` |

<!-- DIAGRAM:7:START -->
```mermaid
flowchart TD
    A["Incoming HTTP Request"] --> B{"Public Route? (/health, /auth/login, /auth/register, /workers, /agent/guest)"}
    B -- "Yes" --> C["Process Request (Rate Limit + Zod Validation)"]
    B -- "No" --> D["authenticate Middleware"]
    D --> E{"Authorization: Bearer Token Present?"}
    E -- "No" --> F["401 Authentication Required"]
    E -- "Yes" --> G["verifyToken (jsonwebtoken)"]
    G --> H{"Valid & Not Expired?"}
    H -- "No" --> I["401 Invalid or Expired Token (Flutter clears token)"]
    H -- "Yes" --> J["Load User via USER_PUBLIC_SELECT (no passwordHash)"]
    J --> K{"User Exists?"}
    K -- "No" --> I
    K -- "Yes" --> L["authorize(...roles) Middleware"]
    L --> M{"req.user.role Allowed?"}
    M -- "No" --> N["403 Forbidden (Access Denied)"]
    M -- "Yes" --> O["Service Ownership Check (e.g. customerId / workerId)"]
    O --> P{"Owns Resource or Allowed Admin?"}
    P -- "No" --> N
    P -- "Yes" --> Q["Execute Controller & Return JSON"]
```
<!-- DIAGRAM:7:END -->

*Figure 12 (Mandatory Diagram 7) — Authentication and Role-Based Access Workflow: Request flow through public bypass, JWT verification, role check, and resource ownership guard.*

---

## 15. Testing and Results

The repository contains **24 Flutter test files** (`kaarigar-app/test/`) and **16 backend test files** (`kaarigar-api/tests/`), plus the full manual/automated matrix in `docs/TEST_CASES.md`.

### Verified Automated Test Runs (Latest Session After Phase 4)

| Suite / Command | Scope | Result | Status |
|---|---|---|---|
| `flutter analyze --no-pub` | Static analysis across all 126 Dart files and tests | 0 errors, 0 warnings | **PASS (Verified)** |
| `flutter test --no-pub` | All 24 Flutter unit & widget test files | 87 / 87 tests passed | **PASS (Verified)** |
| `phase3_guest_security_audit.test.js` | Guest mode public access & private route blocking | 1 / 1 passed | **PASS (Verified)** |
| `phase2_booking_auth_gate.test.js` | Booking authentication gate & role checks | 1 / 1 passed | **PASS (Verified)** |
| `phase2_booking_engine.test.js` | Availability, double-booking (`409`), start code, offers | 4 / 4 passed | **PASS (Verified)** |
| `phase9_security_e2e.test.js` | Auth 401/403/409, early review block, zero `passwordHash`/key leak | 1 / 1 passed | **PASS (Verified)** |

### Remaining Backend Test Files (12 of 16)

The following 12 backend test files exist in `kaarigar-api/tests/` and were **not re-run during the latest turn**; therefore their current run status is listed honestly as **NOT CONFIRMED** (earlier phase runs are documented as passing in `docs/TEST_CASES.md`):
`ai_diagnosis.test.js`, `ai_fair_price.test.js`, `ai_marketplace_assistant.test.js`, `ai_review_analysis.test.js`, `cnic_ocr_verification.test.js`, `health.test.js`, `localization.test.js`, `phase3_chat_uploads.test.js`, `phase4_ai_service.test.js`, `phase7_admin_console.test.js`, `voice_agent_urdu.test.js`, `worker_voice_onboarding.test.js`.

### Core Proposal Section 11 Scenarios (from `docs/TEST_CASES.md`)

- **Valid Login & Session Restore:** HTTP `200`, 7-day JWT stored, redirected to role shell — PASS (recorded in `docs/TEST_CASES.md`).
- **Wrong Credentials & Expired Token:** HTTP `401`, friendly inline message, token cleared on expiry — PASS.
- **Empty Fields & Duplicate Email:** Client validation + HTTP `400` / `409 Conflict` — PASS.
- **403 Forbidden (RBAC):** Customer/worker calling admin routes receives HTTP `403` and is redirected cleanly — PASS.
- **Early Review Rejected:** `POST /reviews` on non-completed booking returns HTTP `400` — PASS.
- **Booking Status Transitions:** Valid lifecycle transitions succeed; invalid transitions (e.g., `pending -> completed`) rejected with HTTP `400` — PASS.
- **Server Unavailable (Offline):** Friendly offline state with Retry CTA, zero uncaught crashes — PASS.
- **Small Screen, Large Font & Dark Mode:** Verified at `320x568` and `1.35x` text scale with 0 overflow exceptions — PASS.
- **Live Cloud End-to-End Test on Railway:** **NOT CONFIRMED** (not executed inside this report-generation turn).

---

## 16. Deployment Architecture

During local development, the backend runs on port `5000` with Prisma's local PGlite 0.6.1 server (`PostgreSQL 19.0`, database `template1`). To allow Android phones to connect from any internet network (avoiding Wi-Fi router AP/client isolation and changing laptop IP addresses), the backend is prepared for **Railway** deployment.

### Railway Configuration Summary

- **Root Directory:** `kaarigar-api` (no static `railway.json` or `Procfile` exists in the repo; settings are configured in the Railway dashboard).
- **Build / Install Hook:** `npm install` automatically executes `"postinstall": "prisma generate"`.
- **Database Migration Command:** `npm run db:migrate:deploy` (`prisma migrate deploy`).
- **Start Command:** `npm start` (`node src/server.js`, listens on `0.0.0.0` and `process.env.PORT`).
- **Required Environment Variables (names only):** `NODE_ENV=production`, `DATABASE_URL`, `JWT_SECRET`, `JWT_EXPIRES_IN`, `CORS_ORIGIN`, `UPLOADS_DIR`, `PRIVATE_UPLOADS_DIR`. *(Optional: `GEMINI_API_KEY`, `OPENAI_API_KEY`.)*
- **Database Export / Migration Note:** A verified SQL backup of the local PGlite database (**566 rows across 11 tables**, including `_prisma_migrations`) was saved outside Git at `C:\Users\Faraz\Desktop\kaarigar-backups\kaarigar-before-railway.sql`. Final completion of restoring that backup into the live Railway PostgreSQL instance is **NOT CONFIRMED** from this local session.

### Android Release APK Build Command

In `kaarigar-app/lib/core/constants/app_constants.dart`, `AppConfig.apiBaseUrl` reads `API_BASE_URL` at compile time via `String.fromEnvironment('API_BASE_URL')` (defaulting to `http://10.0.2.2:5000` on Android emulator or `http://localhost:5000` on web/desktop):

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://kaarigar-flutter-app-production.up.railway.app
```

<!-- DIAGRAM:12:START -->
```mermaid
flowchart LR
    DEV["Developer Workstation"] -- "git push origin main" --> GH["GitHub Repository (Kaarigar-Flutter-app)"]
    DEV -- "flutter build apk --release --dart-define=API_BASE_URL=..." --> APK["Android Release APK"]
    APK --> PHONE["Android User Devices (Any Internet Network)"]

    GH -- "Auto / Manual Deploy (root: kaarigar-api)" --> RW["Railway Backend Service (Node.js + Express 5)"]
    subgraph Railway["Railway Cloud Environment"]
        RW
        PG[("Railway Managed PostgreSQL")]
        VOL["Persistent Volume (UPLOADS_DIR & PRIVATE_UPLOADS_DIR)"]
        ENV["Environment Variables (DATABASE_URL, JWT_SECRET, CORS_ORIGIN)"]
    end

    PHONE -- "HTTPS REST API (kaarigar-flutter-app-production.up.railway.app)" --> RW
    RW -- "postinstall: prisma generate & prisma migrate deploy" --> PG
    RW -- "Read/Write Media & Private CNIC Files" --> VOL
    ENV -. "Injected at Runtime" .-> RW
```
<!-- DIAGRAM:12:END -->

*Figure 13 (Mandatory Diagram 12) — Cloud Deployment Workflow: GitHub-to-Railway backend deployment with managed PostgreSQL, persistent upload volumes, and the Android release APK.*

---

## 17. Application Screenshots

The following **12 screenshots** were captured directly from the running Kaarigar Android application (using seeded demo accounts in Islamabad & Rawalpindi), covering Guest browsing, Authentication, Customer flows, the Worker portal, and the Admin dashboard.

<!-- SCREENSHOTS:START -->
### 17.1 Authentication, Guest Mode & Customer App

| Login Screen | Guest Home Screen | Customer Home Dashboard |
|---|---|---|
| ![Login Screen](screenshots/01_login_screen.jpeg) | ![Guest Home Screen](screenshots/02_guest_home.jpeg) | ![Customer Home Dashboard](screenshots/03_customer_home.jpeg) |
| Sign-in form with EN/Urdu toggle and Server Diagnostics link. | Public browsing before login, 6 categories, Voice & Buddy buttons. | Personalized greeting, AI Diagnosis banner, Marketplace Assistant & trades. |

| Worker Listings | Kaarigar Voice Assistant | Customer My Bookings |
|---|---|---|
| ![Worker Listings](screenshots/04_worker_listings.jpeg) | ![Kaarigar Voice Assistant](screenshots/05_voice_assistant.jpeg) | ![Customer My Bookings](screenshots/06_customer_bookings.jpeg) |
| Verified worker cards with ratings, AI praise lines, PKR rates & Book Now. | EN/Urdu voice assistant showing booking status and 4-digit start code. | Active, Completed, and Cancelled booking tabs with status pill & Track CTA. |

### 17.2 Worker Portal & Admin Dashboard

| Worker Dashboard | Worker My Jobs | Worker Profile & Verification |
|---|---|---|
| ![Worker Dashboard](screenshots/07_worker_dashboard.jpeg) | ![Worker My Jobs](screenshots/08_worker_jobs.jpeg) | ![Worker Profile & Verification](screenshots/09_worker_profile.jpeg) |
| Active job card, Listen button, earnings/rating stats & Voice Help. | Accepted and cancelled job requests with Mark Complete action. | Verified badge, starting rate, skills & Approved CNIC tracker with remark. |

| Worker Reviews & Insights | Admin Dashboard — Overview | Admin Dashboard — Activity |
|---|---|---|
| ![Worker Reviews & Insights](screenshots/10_worker_reviews.jpeg) | ![Admin Dashboard Overview](screenshots/11_admin_overview.jpeg) | ![Admin Dashboard Activity](screenshots/12_admin_activity.jpeg) |
| Rule-based bilingual sentiment counters, praised qualities & star breakdown. | Live platform counts (users, workers, pending reviews, bookings) & chart. | Bookings-by-trade chart, open complaints card & recent activity feed. |
<!-- SCREENSHOTS:END -->

---

## 18. Conclusion

Kaarigar demonstrates how a well-structured, beginner-maintainable mobile marketplace can solve real-world home-service trust and usability problems in Pakistan using a focused, locked technology stack. Across 126 Flutter files, 65 Express REST endpoints, 10 PostgreSQL/Prisma models, and 6 schema migrations, the project delivers guest browsing, seamless booking authentication, private CNIC verification with OCR, double-booking prevention, bilingual English/Urdu support, and honest, working intelligent features that require zero paid external API keys. With Railway cloud deployment readiness in place, Kaarigar provides a strong, practical foundation for real-world deployment and future expansion.

---

*For standalone copies of all 13 Mermaid diagrams, see `docs/KAARIGAR_DIAGRAMS.md`. For a separate presentation script and viva guide, see `docs/KAARIGAR_VIVA_PREPARATION.md`.*
