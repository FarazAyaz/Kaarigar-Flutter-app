# Kaarigar v3 — 10-Minute End-to-End Live Demo Script (`docs/DEMO_SCRIPT.md`)

**Preparation before starting (2 minutes):**
1. Terminal 1: `cd kaarigar-api && npm run db:local` (keep running on port `51214`).
2. Terminal 2: `cd kaarigar-api && npm run db:migrate && npm run db:seed && npm run dev` (verify `http://localhost:5000/health`).
3. Terminal 3: `cd kaarigar-app && flutter run -d chrome` (or `flutter run` on Android emulator — automatically uses `http://10.0.2.2:5000`).

**Demo Accounts (seeded in PostgreSQL):**
- **Customer:** `sara.ahmed@demo.kaarigar.pk` / `Kaarigar!Demo#2026`
- **Verified AC Worker:** `bilal.ac@demo.kaarigar.pk` / `Kaarigar!Demo#2026`
- **Unverified Worker (for Admin approval):** `salman.electrician@demo.kaarigar.pk` / `Kaarigar!Demo#2026`
- **Admin:** `admin@kaarigar.pk` / `Kaarigar!Admin#2026`

---

## Minute-by-Minute Walkthrough

### 0:00 – 1:30 · Auth & Role-Based Routing
1. Open the app → Splash logo animation → Onboarding / Role Choice (`W1`).
2. Try wrong password → show clean inline error (`Invalid email or password`).
3. Sign in as **Customer** (`sara.ahmed@demo.kaarigar.pk`) → lands on `M1` Home with Navy hero, 6 trade tiles (`Electrician, Plumber, AC, Carpenter, Mechanic, Painter`), EN/اردو toggle, and Notification bell.

### 1:30 – 3:00 · AI Problem Diagnosis (`M2` / `CM2`) & Search (`M3` / `M4`)
1. Tap the **Camera / AI Diagnosis** button on `M1` Home.
2. Type `"AC chal raha hai lekin thandi hawa nahi aa rahi aur paani tapak raha hai"` (or attach a photo) → tap **Diagnose Problem**.
3. Show AI-pink result card: **Issue title**, **Confidence bar**, **Trade: AC Technician**, **Fair Price PKR range (Rs 2,200 – 4,000)**, **Urdu brief + Listen TTS**, and Urgency pills (`Right now`).
4. Tap **See available AC Technicians** → `M3` Search filtered to verified & available AC technicians with distance/ETA.
5. Open **Bilal AC Expert** (`M4`) → show **Rating | Jobs | On-time %**, **AI Review Summary pink card**, **Recent Work Photos**, and tap **Request**.

### 3:00 – 4:30 · Booking Request (`CM3`) & Double-Booking Guard (`CM6`)
1. In `BookingFormScreen`, show pre-filled AI diagnosis & fair price range, pick `Right now`, enter address `House 12, St 5, G-10/2`, submit → `CM5` Booking Confirmed → tap **Track** (`M6`).
2. Note the live 5-step tracker (`Requested`).

### 4:30 – 7:00 · Worker Urdu-First Flow (`W6`, `WM1`, `W7`, `W8`, `W9`)
1. Sign in as **Bilal AC Expert** (`bilal.ac@demo.kaarigar.pk`), switch language to **اردو** (RTL + Noto Nastaliq Urdu + Listen TTS button).
2. Show the Navy `"میں کام کے لیے تیار ہوں"` Available switch and incoming booking request (or `WM1` 45s call alert with ringtone + Urdu read-out).
3. Tap **Accept** → worker is automatically marked **Busy** in a DB transaction (`FOR UPDATE` lock prevents double-booking!).
4. Open **Chat** (`W7`) → send Urdu quick reply (`جی میں آ رہا ہوں` → auto-translated to English) and open `WM3` **Counter-Price Sheet** (`+/- Rs 100` steps) to send `Rs 3,200`.
5. On Customer (`M6`), show the big **4-digit Start Code** card (`XXXX`).
6. On Worker (`W8` Active Job), tap **I'm on the way (~15 min)**, then enter the customer's **4-digit Start Code** → job transitions to `In Progress`.
7. Tap **Mark Job Complete** (`WM5` cash received + optional photo) → `W9` **Job Done** → tap **Go available again**.

### 7:00 – 8:00 · 4-Aspect & Voice Review (`M7`)
1. Back on Customer (`M8` Completed tab), tap **Leave Review**.
2. Rate overall stars + 4 aspects (`Quality`, `On time`, `Fair price`, `Behaviour`), tap quick tags, optionally attach a voice review, and submit.
3. Point out that attempting to review an incomplete booking is rejected with `400` ("only after Completed").

### 8:00 – 10:00 · Responsive Admin Console (`A1`–`A5`) & Security
1. Sign in as **Admin** (`admin@kaarigar.pk`) — resize Chrome wide (`>= 900px`) to show the dark-navy **`NavigationRail`** console (`A1`–`A5`).
2. **A1 Overview**: Stat cards, `WeeklyTradeChart` (`CustomPainter`), Live Worker Status (`Free / Busy / Offline`), and **`0 double-bookings`** verified check.
3. **A2 Workers & A5 Verification**: Open `Salman Raza` pending verification → show CNIC image + ML Kit OCR Extracted Text panel → Approve! Also toggle **All Workers** to show Suspend/Unsuspend.
4. **A3 Bookings**: Show live booking list with worker live status & `Code verified ✓` timestamps.
5. **A4 Reviews & Flags**: Show AI-flagged review card → demonstrate `Keep` / `Remove` / `Message user` + Trust Score panel.
