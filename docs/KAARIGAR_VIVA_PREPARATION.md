# Kaarigar — Presentation Script & Viva Preparation Guide

**Project:** Kaarigar — Smart Home Services Marketplace (Islamabad & Rawalpindi, Pakistan)  
**Team:** Faraz Ayaz Khan (2501320) • Umair Ahmed Farooqi (2501377) • Armad Ayaz (2501341) • Sufian (2501392)

This guide explains the entire Kaarigar project in **short, simple words** so every team member can present confidently and answer examiner questions accurately.

---

## 1. Simple 2-Minute Opening Pitch (Whole Project)

> "Assalam-o-Alaikum. Our project is **Kaarigar**, a smart home-services marketplace for Islamabad and Rawalpindi. It connects customers with verified **electricians, plumbers, AC technicians, carpenters, mechanics, and painters**.
>
> Normally, people find technicians through random phone numbers, with no verification, no clear price range, and no review history. Also, many local workers prefer **Urdu and voice** instead of typing in English.
>
> Kaarigar solves this with one Flutter mobile app serving **four experiences**:
> 1. **Guests** can open the app and browse workers right away without signing up.
> 2. **Customers** can sign in, search workers, book a service, track job progress, chat, get price estimates, and leave a review after completion.
> 3. **Workers** can create a profile by form or voice, scan and upload their CNIC for verification, accept jobs, and enter a 4-digit start code when starting work.
> 4. **Admins** manually review private CNIC images, approve or reject workers, suspend bad accounts, and resolve complaints.
>
> Technically, the app uses **Flutter and Dart** with **Provider** on the frontend, **Node.js and Express** for our REST API backend, **PostgreSQL with Prisma** for the database, **JWT** for security, and **Railway** for cloud hosting. Our smart features—CNIC OCR, Kaarigar Buddy chatbot, voice booking, diagnosis, fair price estimation, and review analysis—work right now using on-device libraries, rule-based logic, and real database data, without needing paid external AI API keys."

---

## 2. How the Project Works (6-Step End-to-End Workflow)

1. **Open & Explore (Guest Mode):** A user opens the app, switches between English or Urdu, picks a trade (e.g., Electrician), or asks **Kaarigar Buddy** for help. The app fetches only public worker info.
2. **Book & Sign In Gate:** When the guest taps **Book Now**, the app saves that worker, asks them to **Sign In** or **Create Account**, and takes them straight back to the booking form.
3. **Booking Created:** The customer fills in the problem, address, and time. The server checks that the worker is verified and free (preventing double-booking) and creates a **4-digit start code** (only the customer can see it).
4. **Worker Responds:** The worker gets the request, can **Accept** or **Decline**, chat with the customer (text, voice note, or price offer), and tap **On the Way**.
5. **Start & Complete:** At the customer's door, the customer shares the 4-digit start code. The worker enters it to mark the job **In Progress**, then marks it **Completed** (with an optional photo).
6. **Review or Complaint:** Only after the job is **Completed** can the customer leave **one** 1–5 star review (or file a complaint if something went wrong).

---

## 3. Simple Plain-English Glossary of Technical Terms

| Term | Simple Meaning (How to Say It in Viva) | Where Used in Kaarigar |
|---|---|---|
| **Flutter & Dart** | Google's toolkit and language for building mobile apps from one codebase. | `kaarigar-app/` (126 files, 27 screens) |
| **Provider** | A simple state manager that shares data (like logged-in user or language) across screens and updates UI automatically. | 10 providers (e.g., `AuthProvider`, `BookingProvider`) |
| **REST API / HTTP / JSON** | A standard way for the phone app to talk to the server using URLs (GET, POST, PATCH, PUT) and lightweight JSON data. | 65 endpoints in `kaarigar-api` |
| **Node.js & Express.js** | JavaScript runtime and web framework that runs our backend server. | `kaarigar-api/src/app.js` (Express 5) |
| **Middleware** | Checkpoint functions that run *before* a route executes (for security headers, rate limits, checking JWT, validating input). | `auth.js`, `rateLimiter.js`, `validate.js` |
| **JWT (JSON Web Token)** | A digitally signed digital "pass" given after login. The phone sends it in every protected request so the server knows who you are. | Expires in 7 days; saved in `flutter_secure_storage` |
| **bcrypt** | A one-way hashing library that scrambles passwords before saving them so nobody—not even the admin—can read real passwords. | `auth.service.js` (12 salt rounds) |
| **RBAC (Role-Based Access Control)** | Rules that allow each role (`customer`, `worker`, `admin`) to access only their own allowed screens and endpoints. | `authorize(...roles)` middleware |
| **PostgreSQL** | A reliable relational database that stores data in linked tables (like Users, Workers, Bookings, Reviews). | 10 application tables + 12 enums |
| **Prisma ORM** | A tool that lets us define database tables in `schema.prisma` and query PostgreSQL cleanly using JavaScript instead of raw SQL. | `kaarigar-api/prisma/schema.prisma` |
| **Migration** | A version-controlled SQL file that safely updates the database structure over time. | 6 migrations in `prisma/migrations/` |
| **Zod** | A validation library that checks incoming API data (email format, password length, rating 1–5) and returns clear `400` errors. | `src/validators/*.js` |
| **Helmet & CORS** | `helmet` adds protective HTTP headers; `cors` controls which client origins are allowed to call the API. | `src/app.js` |
| **Rate Limiting** | Stops abuse or brute-force login attacks by limiting how many requests one user/IP can send in a time window. | Auth: 25/15m, API: 900/15m, Chat: 80/5m, AI: 60/15m |
| **HTTP Polling** | The app asks the server every few seconds "any new messages since timestamp X?" instead of keeping a permanent WebSocket open. | `PollingService` + `?after=` in `ChatScreen` |
| **Multer** | Backend middleware for handling uploaded files (photos, voice notes, CNIC images) with type and size limits. | `src/middleware/upload.js` |
| **OCR (Optical Character Recognition)** | Technology that reads printed text out of an image (like a CNIC photo). | ML Kit (phone) & `tesseract.js` (server) |
| **STT & TTS** | **Speech-to-Text** turns spoken voice into text; **Text-to-Speech** reads text replies out loud. | `speech_to_text` & `flutter_tts` |
| **Rule-Based Fallback** | Smart if-else/keyword/regex logic using our real database so AI features still work accurately when no paid cloud AI key is configured. | `guestBuddy.js`, `diagnosisEngine.js`, `llmPolish.js` |
| **RTL (Right-to-Left)** | Text and layout direction used for Urdu, flipped automatically when the user selects Urdu. | `LocaleProvider` |
| **Railway** | Cloud platform that hosts our Node.js backend, PostgreSQL database, and persistent file storage online over HTTPS. | `kaarigar-flutter-app-production.up.railway.app` |
| **APK & `--dart-define`** | An APK is the installable Android app file. `--dart-define=API_BASE_URL=...` passes the live server URL when building the APK. | `AppConfig.apiBaseUrl` |
| **`trust proxy`** | Tells Express it is behind Railway's reverse proxy so rate limiting counts real user IPs, not the proxy's IP. | `app.set('trust proxy', 1)` in `app.js` |

---

## 4. Module-by-Module Viva Questions & Answers

### Module 1: Backend — Faraz Ayaz Khan (2501320)

1. **Q: How is your backend folder structured?**  
   **A:** Clean layers: `routes` (URL mapping) → `middleware` (auth, rate limit, upload, Zod validation) → `controllers` (HTTP request/response) → `services` (business logic and Prisma queries) → `utils` (env, JWT, Prisma client, i18n).
2. **Q: What happens if a customer sends a request to `/admin/stats`?**  
   **A:** `authenticate` passes (valid JWT), then `authorize('admin')` rejects it with **HTTP 403 Forbidden**.
3. **Q: How do you prevent a user from registering themselves as an admin?**  
   **A:** The Role Choice screen only shows Customer and Worker, and the backend Zod validator rejects `role: "admin"` with **HTTP 400**.
4. **Q: What HTTP status codes do you use most?**  
   **A:** `200` OK, `201` Created, `400` Bad Request (validation/early review), `401` Unauthorized (missing/expired token or wrong login), `403` Forbidden (wrong role/not owner), `404` Not Found, `409` Conflict (duplicate email, duplicate review, duplicate pending verification, or worker busy), `429` Too Many Requests (rate limit / 5 wrong start codes).
5. **Q: How are production errors handled safely?**  
   **A:** In `errorHandler.js`, when `NODE_ENV=production`, unexpected errors log minimal diagnostic info for Railway logs and send a generic safe message to the client—never stack traces or secrets.

### Module 2: Frontend — Umair Ahmed Farooqi (2501377)

1. **Q: Why did you choose Provider and built-in Navigator instead of GetX or GoRouter?**  
   **A:** Our proposal locked the stack to Provider and Flutter's built-in Navigator. It keeps dependencies small, predictable, and easy to debug.
2. **Q: How does the app remember the user's login after closing and reopening?**  
   **A:** The JWT is saved in `flutter_secure_storage`. On startup, `SplashScreen` calls `GET /auth/me`. If valid, it routes to the user's role shell; if expired (`401`), it clears storage and shows the guest/login flow.
3. **Q: How does the Booking Authentication Gate work?**  
   **A:** When a guest taps **Book Now**, we store their pending booking intent (worker & context) and show a friendly Sign In / Create Account dialog. After they authenticate as a customer, the app automatically navigates to that exact worker's `BookingFormScreen`. If they log in as a worker or admin, customer-only booking is blocked.
4. **Q: How does English and Urdu switching work?**  
   **A:** `LocaleProvider` holds the active locale (`en` or `ur`), updates `MaterialApp`'s directionality (LTR/RTL), and applies Urdu-friendly line heights (`>= 1.8`) across all screens.
5. **Q: What happens if the server is offline or unreachable?**  
   **A:** `ApiClient` catches network exceptions and 15-second timeouts, turning them into a friendly `ApiException` shown with a Retry button. Users can also open `ServerDiagnosticsScreen` from the Login screen or Profile to test `/health`.

### Module 3: AI Integrations — Armad Ayaz (2501341)

1. **Q: Did you really use an external LLM like ChatGPT or Gemini?**  
   **A:** We wrote optional REST adapters for Gemini and OpenAI (`geminiProvider.js`, `openaiProvider.js`), but **no API keys are configured locally right now**. Every core AI feature runs honestly on local/server libraries and deterministic rule-based fallbacks, and we never use ElevenLabs or Vapi.
2. **Q: How does CNIC OCR work? Does it verify with NADRA?**  
   **A:** It uses **Google ML Kit** on-device and **Tesseract.js (WASM)** on the Node.js backend to read text from front/back CNIC images, then regex extracts the `5-7-1` CNIC number, names, and dates. Unreadable fields return `null` (never guessed). It does **not** connect to NADRA—an admin approves manually.
3. **Q: What is the difference between Kaarigar Buddy and Voice Booking?**  
   **A:** **Kaarigar Buddy** is a public, text-only, 100% rule-based chatbot (`POST /agent/guest`) for both guests and customers; it can search public workers and answer FAQs, never accessing private data. **Voice Booking** (`POST /agent/parse`) requires login, uses microphone STT and spoken TTS, tracks multi-turn sessions in memory (30-min TTL), and can execute real actions like booking or cancelling—only after explicit confirmation via `POST /agent/confirm`.
4. **Q: How does Smart Fair Price Estimation calculate PKR ranges?**  
   **A:** It checks real `worker_profiles.rate` and completed bookings in PostgreSQL first. If there isn't enough history, it uses clearly labelled configurable baselines (e.g., Electrician 1,000, Plumber 900, AC 1,600, Carpenter 1,200, Mechanic 1,100, Painter 1,800 PKR) and always shows a disclaimer that final price depends on inspection.
5. **Q: How does AI Review Analysis handle Urdu and Roman Urdu?**  
   **A:** `reviewAnalysis.service.js` reads real reviews (requiring at least 3 for insights) and checks English, Urdu, and Roman Urdu keyword lists with **negation handling** (like `"not"`, `"nahi"`, `"نہیں"`) to classify sentiment as Positive, Neutral, or Negative and extract themes.

### Module 4: Database — Sufian (2501392)

1. **Q: How many tables and enums are in the database?**  
   **A:** **10 application tables** (`users`, `worker_profiles`, `verification_requests`, `bookings`, `price_offers`, `messages`, `reviews`, `review_flags`, `complaints`, `ai_cache`), plus Prisma's `_prisma_migrations` table, and **12 enums**.
2. **Q: Explain the main relationships in your ER diagram.**  
   **A:** `User` to `WorkerProfile` is **1:1 optional** (only workers have one). `User` to `Booking` is **1:N** (as customer). `WorkerProfile` to `Booking` is **1:N**. `Booking` to `Review` is **1:1 optional** (`booking_id` is unique). `Booking` to `Message` and `PriceOffer` are **1:N**.
3. **Q: How does the database enforce "one review per booking" and "no duplicate emails"?**  
   **A:** Through PostgreSQL `UNIQUE` constraints (`@unique` in Prisma) on `Review.bookingId` and `User.email`. Even if two requests hit at the same millisecond, the database blocks duplicates (Prisma error `P2002` -> HTTP `409`).
4. **Q: What happens when an admin approves a worker's verification?**  
   **A:** Both updates—setting `VerificationRequest.status = 'approved'` and `WorkerProfile.isVerified = true`—run inside a **database transaction** so they either both succeed or both roll back together.
5. **Q: How do you safely move the database schema to Railway?**  
   **A:** We run `prisma migrate deploy` to apply our 6 versioned migration files. We also exported a verified SQL backup of our local PGlite data (566 rows across 11 tables) outside Git before migrating.

---

## 5. Golden Rules for Your Presentation Day

- **Be 100% honest about AI:** Say "Optional Gemini/OpenAI hooks are built, and right now everything runs reliably on rule-based logic, ML Kit, and Tesseract.js without paid keys." Examiners love honesty and despise exaggerated claims.
- **Be honest about scope:** If asked about payments, live maps, NADRA, or Socket.IO, say "Those were intentionally kept out of scope for this phase to follow the proposal's locked stack and are listed in Future Enhancements."
- **Do NOT claim partial features are complete:** Mention clearly that `ForgotPasswordScreen` is UI-only and price negotiation currently works inside `ChatScreen` (not yet as inline buttons on worker incoming dashboard cards).
- **Split speaking time evenly:** ~1 min intro (Faraz) → 1.5 min Backend & Security (Faraz) → 1.5 min Frontend & Demo (Umair) → 1.5 min AI Features (Armad) → 1.5 min Database & ER (Sufian) → Q&A.
