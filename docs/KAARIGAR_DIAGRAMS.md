# Kaarigar — System Architecture and Workflow Diagrams

**Project:** Kaarigar — Smart Home Services Marketplace (Islamabad & Rawalpindi, Pakistan)  
**Repository Snapshot:** Commit `dce8485` (actual implemented codebase — no invented steps)

This document contains all **13 mandatory diagrams** written in valid Mermaid syntax. Optional, partial, or manual steps are explicitly marked so the diagrams remain faithful to the implemented code.

---

## 1. Overall System Architecture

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

**Explanation:** Kaarigar follows a standard three-tier client-server architecture. The Flutter application communicates with the Node.js and Express 5 backend over HTTP/REST using JSON payloads and Bearer JWT tokens stored securely on the device. The backend validates requests through middleware, applies business rules and AI/rule-based logic, stores structured records in PostgreSQL through Prisma ORM, and separates public media uploads from private CNIC documents on disk.

---

## 2. Customer Registration and Login Workflow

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

**Explanation:** Customers register with email, Pakistani phone number, and password (minimum 8 characters with letters and numbers). The backend enforces validation with Zod, rejects duplicate emails with HTTP 409, hashes passwords using bcrypt (12 salt rounds), and returns a signed 7-day JWT. Neither registration nor login ever returns `passwordHash`. If the user logged in after tapping "Book Now" as a guest, the app automatically resumes that pending booking.

---

## 3. Worker Registration and CNIC Verification Workflow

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

**Explanation:** After registering and creating a `WorkerProfile`, a worker uploads their CNIC front and back images along with identity and skill details. Sensitive CNIC files are saved outside the public `/uploads` folder in `PRIVATE_UPLOADS_DIR` and can only be viewed by the owning worker or an admin. Verification is reviewed manually by an admin (there is **no NADRA API integration**). Approving updates both the request and `worker_profiles.isVerified = true` inside a database transaction.

---

## 4. Customer Service Search and Worker Selection Workflow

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

**Explanation:** Both unauthenticated guests and signed-in customers can browse the six supported service categories, apply search or area/price/rating/verified filters, and inspect full public worker profiles. The `GET /workers` and `GET /workers/:id` endpoints return only public, non-sensitive worker data (never CNIC files or email/password fields).

---

## 5. Complete Booking Workflow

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

**Explanation:** Booking is protected by an authentication gate introduced in Guest Mode Phase 2. Guests are prompted to sign in or create an account while the app remembers their chosen worker and returns them directly to the booking form afterward. The server verifies that the worker is verified and not currently busy (returning HTTP 409 `WORKER_BUSY` with alternatives if occupied), generates a 4-digit start code visible only to the customer, and enforces valid lifecycle transitions through completion.

---

## 6. Customer and Worker Communication Workflow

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

**Explanation:** Kaarigar intentionally uses HTTP polling (`?after=` incremental timestamps via `PollingService`) instead of Socket.IO to respect the locked REST technology stack. Both text messages (with optional English/Urdu translation) and audio voice notes (up to 2 MB) are supported. Price offers can be sent and accepted/rejected inside `ChatScreen` using `CounterPriceSheet`, updating `bookings.agreedPrice` upon acceptance. Note: adding inline counter-offer controls directly on the worker's incoming bookings dashboard cards remains a planned/partial enhancement.

---

## 7. Authentication and Role-Based Access Workflow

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

**Explanation:** Every protected endpoint runs through two Express middleware layers in `kaarigar-api/src/middleware/auth.js`: `authenticate` validates the JWT signature, expiry, and database user existence, while `authorize(...roles)` restricts access to `customer`, `worker`, or `admin`. Service-layer checks then verify record ownership (for example, preventing one customer from reading another customer's booking). On HTTP 401, the Flutter `ApiClient` clears the stored JWT and triggers logout.

---

## 8. CNIC OCR Processing Workflow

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

**Explanation:** CNIC OCR works without any external cloud OCR API or Python service. On mobile devices, Flutter supports on-device scanning via `google_mlkit_text_recognition`, while the Node.js backend provides `POST /verification/scan-cnic` powered by `tesseract.js` (pure JavaScript/WASM). Both paths use regex patterns to extract the 5-7-1 CNIC format, name, father/husband name, and dates, returning `null` for unreadable fields instead of guessing. Workers can edit every field before submission, and final approval is always manual.

---

## 9. Kaarigar Buddy Chatbot Workflow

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

**Explanation:** Kaarigar Buddy is a public, text-based chatbot available to both guests and signed-in customers via a floating button with a custom vector mascot (`KaarigarBuddyIcon`). It runs strictly through `POST /agent/guest` and `src/services/agent/guestBuddy.js` using **100% rule-based logic** with zero external LLM calls. When users ask for workers, it queries live public verified worker records from PostgreSQL. Private actions never expose account data through this endpoint; instead they route guests to authentication or signed-in customers to protected screens.

---

## 10. Voice Booking Workflow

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

**Explanation:** Voice Booking uses on-device Speech-to-Text (`speech_to_text`) to capture English or Urdu speech, sends the transcript to `POST /agent/parse`, and maintains multi-turn context in an in-memory session store (`sessionStore.js`, 30-minute timeout, max 500 sessions). All database lookups and slot extraction are performed deterministically on the server. If a live `GEMINI_API_KEY` or `OPENAI_API_KEY` is configured, `llmPolish.js` optionally improves conversational wording; currently both keys are **unconfigured**, so replies are returned immediately using the grounded rule-based fallback. Mutating actions like creating or cancelling a booking always require explicit confirmation via `POST /agent/confirm`. Finally, `flutter_tts` reads the response aloud.

---

## 11. Database ER Diagram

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

**Explanation:** The ER diagram directly reflects the **10 Prisma models** defined in `kaarigar-api/prisma/schema.prisma` (plus Prisma's internal `_prisma_migrations` table). Key integrity rules include: one-to-one mapping between `User` and `WorkerProfile`, unique `email` on `User`, unique `booking_id` on `Review` (preventing duplicate reviews per booking), and cascading/nullifying foreign keys. `AiCache` is a standalone table keyed by SHA-256 hashes used to cache diagnosis and AI responses with expiration timestamps.

---

## 12. Cloud Deployment Workflow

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

**Explanation:** The backend is prepared for Railway cloud hosting so Android users can connect from any internet connection rather than a laptop's local Wi-Fi. Railway deploys the `kaarigar-api` directory from GitHub, runs `postinstall` (`prisma generate`), starts `node src/server.js`, and trusts the single reverse proxy (`app.set('trust proxy', 1)`) for accurate rate limiting. Database schema updates are applied via `prisma migrate deploy`, and persistent volumes are mapped via `UPLOADS_DIR` and `PRIVATE_UPLOADS_DIR` so uploaded files survive restarts. Note: no static `railway.json` or `Procfile` is stored in the repository; service settings and persistent volume paths are configured inside the Railway dashboard.

---

## 13. Four-Module Team Architecture Diagram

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

**Explanation:** The project is divided cleanly into four cooperating modules. The **Frontend** module (Umair Ahmed Farooqi) delivers the mobile experience and communicates with the **Backend** module (Faraz Ayaz Khan) over REST APIs. The **AI Integrations** module (Armad Ayaz) plugs into both the client (on-device ML Kit, STT, TTS) and backend (Tesseract.js, Kaarigar Buddy, diagnosis, pricing, review analysis, and optional LLM hooks). All persistent marketplace data, constraints, and migrations are managed by the **Database** module (Sufian) using PostgreSQL and Prisma ORM.
