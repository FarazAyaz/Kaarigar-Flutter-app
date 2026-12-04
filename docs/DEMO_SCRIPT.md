# Kaarigar — Live Presentation Demo Script (Proposal Section 15)

**Total Estimated Time:** 7–9 minutes
**Target Environment:** Local `kaarigar-api` (`http://localhost:5000`) + PostgreSQL (`npm run db:local`) + `kaarigar-app` on Android Emulator or Chrome Mobile View (`390×844`).

---

## Pre-Demo Checklist (2 Minutes Before Presenting)

1. Start PostgreSQL (`cd kaarigar-api && npm run db:local`).
2. Start Express API (`cd kaarigar-api && npm run dev`) and confirm `http://localhost:5000/health` returns `"database": "connected"`.
3. Optionally reset seed state if rehearsed earlier (`npm run db:seed`).
4. Launch `kaarigar-app` (`flutter run` on emulator or `flutter run -d chrome` in DevTools phone view).
5. Keep Postman open with `docs/kaarigar-api.postman_collection.json` ready for quick security/RBAC proof.

---

## Act 1 — First Launch, Onboarding & Auth Security (1.5 min)

1. **Splash & Onboarding**:
   - Launch the app fresh → show animated Kaarigar logo → walk through the 3 onboarding slides highlighting Islamabad/Rawalpindi verification, upfront PKR rates, and authentic reviews.
   - Tap **Get Started** → lands on **Role Choice** (point out **Admin** cannot be self-registered).
2. **Client & Server Validation**:
   - Navigate to **Sign In** → tap **Sign In** with empty fields to show inline Dart validation.
   - Enter `areeba.khan@demo.kaarigar.pk` + wrong password → show live `401` mapped banner `"Invalid email or password"` with loading spinner disabling the CTA.
   - *(Optional)* Long-press the Kaarigar brand logo to briefly show the hidden **Design Gallery** toggling **Light / Dark** themes.

---

## Act 2 — Worker Profile Setup & Verification Submission (2 min)

1. Tap **Create Account** → pick **Worker** → fill name, email, Pakistani mobile (`0300-1234567`), password (show live **Password Strength Meter** reaching `Strong`), confirm password, accept Terms → **Create Worker Account**.
2. Lands on **Worker Profile** tab showing the amber **Complete Your Profile to Get Verified** banner (emphasize business rule: unverified workers are NOT visible as Verified).
3. Tap **Start 3-Step Profile Wizard**:
   - **Step 1**: Choose `Electrician` and area `F-8`.
   - **Step 2**: Pick skills (`UPS Installation`, `House Wiring`) and rate `Rs. 1500`.
   - **Step 3**: Add short bio, inspect live `WorkerCard` preview, tap **Save Profile**.
4. Tap **Apply for Verification**:
   - Point out the modular **Scan ID with OCR (Coming Soon)** hook (`IdScannerService`) designed for future CNIC OCR.
   - Pick an ID photo via **Choose Photo**, enter CNIC & skill experience, tap **Submit Verification Request**.
   - Show the **Verification Status Tracker** switch to **Pending Review** (with uploaded photo preview and duplicate-request lock).
5. Sign out.

---

## Act 3 — Admin Dashboard & Transactional Verification Approval (1.5 min)

1. Sign in as **Admin**: `admin@kaarigar.pk` / `Kaarigar!Admin#2026`.
2. Show **Admin Dashboard**: live PostgreSQL stat cards (`Total Users`, `Workers`, `Pending Reviews`, `Bookings`, `Open Complaints`) + **Recent Activity** feed.
3. Open **Verifications** tab (note the live pending badge) → filter `Pending` → tap the newly submitted worker.
4. Review worker profile, credentials, and zoomable ID photo → tap **Approve** → enter admin remark in bottom sheet → confirm in dialog.
5. Point out that approval runs inside `prisma.$transaction`, atomically setting `verification_requests.status = approved` AND `worker_profiles.isVerified = true`.
6. Sign out.

---

## Act 4 — Customer Discovery, Booking, Completion & Review (2.5 min)

1. Sign in as **Customer**: `areeba.khan@demo.kaarigar.pk` / `Kaarigar!Demo#2026`.
2. **Home Discovery**:
   - Show greeting, search bar, 4 category tiles, and **Top-Rated Verified** carousel.
   - Tap the **Filter** button → filter by `F-8`, `Verified Workers Only`, `Sort: Top Rated` → tap **Apply Filters**.
3. **Worker Detail & Booking**:
   - Tap the newly verified worker (show smooth Hero avatar + page transition, emerald **Verified** badge, skills, PKR rate).
   - Tap sticky **Book Now** → enter description, Islamabad address, pick a future date & time → tap **Confirm Booking Request** → show **Booking Request Sent!** confirmation → tap **View My Bookings** (`Active` tab shows `Pending` pill — note there is NO review button yet).
4. **Worker Accepts & Completes**:
   - Sign in as the worker → **Jobs** tab shows pending request badge → tap **Accept** (`Pending` → `Accepted`) → tap **Mark Complete** + confirm (`Accepted` → `Completed`).
5. **Customer Reviews & Files Complaint**:
   - Sign back in as Customer (`areeba.khan@demo.kaarigar.pk`) → **Bookings → Completed** → tap **Leave Review**, select 5 stars, write review, submit → flips to **Reviewed**.
   - Tap the flag icon → select reason chip (`Late / No-Show`), enter details, submit complaint → open **Profile → My Complaints** showing `Open`.

---

## Act 5 — Admin Complaint Resolution, Security & Offline Proof (1 min)

1. Sign in as **Admin** (`admin@kaarigar.pk`) → **Complaints** tab → tap **Resolve**, enter resolution remark, confirm → status updates to `Resolved`.
2. **Offline Resilience Proof**: Stop the Express API (`Ctrl+C`) and pull-to-refresh in the app → show friendly **Server Unreachable** error state with **Try Again** button (zero crash).
3. **Automated Quality Summary**: Mention `flutter analyze` (`0` issues), `flutter test` (`25/25` passing), and Postman RBAC `403` / `401` / rate-limit protection.
