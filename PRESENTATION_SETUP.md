# Kaarigar — Permanent Startup, Multi-Device Wi-Fi & Presentation Setup Guide

This guide explains how to start, verify, build, test on multiple Android phones, and safely stop **Kaarigar** using **Windows PowerShell**.

---

## Daily 3-Command Cheatsheet

Open **Windows PowerShell** in `C:\Users\Faraz\Desktop\kaarigar`:

| Task | Command |
|---|---|
| **1. Start everything** (DB + Backend + Checks) | `.\start-kaarigar.ps1` |
| **2. Build LAN Release APK** (uses current Wi-Fi IP) | `.\start-kaarigar.ps1 -BuildApk` |
| **3. Stop Kaarigar safely** | `.\stop-kaarigar.ps1` |
| **Preflight health check** | `.\check-kaarigar.ps1` |
| **LAN & Firewall diagnostics** | `.\check-lan-kaarigar.ps1` |

> **One Common API URL for All Android Phones:** Both USB-connected phones and Wi-Fi phones share the **same dynamically detected laptop Wi-Fi IPv4 URL** (for example `http://<YOUR_LAPTOP_WIFI_IP>:5000`), so one single APK works across all phones on the same Wi-Fi/hotspot without needing `adb reverse`.

---

## 1. One Command to Start Everything

- **Folder**: `C:\Users\Faraz\Desktop\kaarigar`
- **Terminal**: Windows PowerShell
```powershell
cd C:\Users\Faraz\Desktop\kaarigar; .\start-kaarigar.ps1
```
**What it does automatically:**
1. Checks Node.js, npm, Flutter, ADB, and `kaarigar-api\.env`.
2. Checks PostgreSQL with a real `SELECT 1` query (`node src/utils/checkDb.js`) and starts local Prisma Postgres (`npm run db:local`) only if needed.
3. Starts the Express backend (`0.0.0.0:5000`) only if it is not already healthy (never starts duplicate servers or kills an already-healthy server).
4. Detects your active laptop Wi-Fi IPv4 address (ignoring disconnected and `169.254.x.x` adapters).
5. Verifies `GET /health` on **both** `localhost:5000` and `<YOUR_WIFI_IP>:5000`.
6. Checks Windows Firewall and whether your Wi-Fi profile is `Private` or `Public`.
7. Checks connected ADB devices and whether your existing `app-release.apk` matches your current Wi-Fi IP.
8. Displays your final readiness status and exact run/build commands.

**Expected output:**
```text
[PASS] PostgreSQL connected (SELECT 1 OK)
[PASS] Express backend started and healthy (env=development)
[PASS] Express listening on all interfaces (0.0.0.0:5000)
[PASS] Active LAN interface: Wi-Fi -> <YOUR_WIFI_IP> (Profile: Private)
[PASS] LAN health check succeeded on laptop (http://<YOUR_WIFI_IP>:5000/health)
Status: READY
```

---

## 2. One Command to Build the Release APK (Multi-Device LAN)

Whenever you want to generate a standalone APK for multiple Android phones (or after your laptop connects to a different Wi-Fi/hotspot):
```powershell
cd C:\Users\Faraz\Desktop\kaarigar; .\start-kaarigar.ps1 -BuildApk
```
- **Output APK path:** `C:\Users\Faraz\Desktop\kaarigar\kaarigar-app\build\app\outputs\flutter-apk\app-release.apk`
- The script records the built API URL in `.kaarigar-build-meta.json` so future `.\start-kaarigar.ps1` runs automatically warn you if your laptop's Wi-Fi IP changes.
- To build **and** immediately install onto any USB-connected Android phone(s):
  ```powershell
  cd C:\Users\Faraz\Desktop\kaarigar; .\start-kaarigar.ps1 -BuildApk -InstallApk
  ```

---

## 3. One-Time Windows Firewall & Private Wi-Fi Setup (Required for Phones)

Never disable Windows Firewall. Instead, allow only **TCP Port 5000 inbound on Private networks** and ensure your Wi-Fi/hotspot is marked **Private** (not Public).

1. **Check current status** (normal PowerShell):
   ```powershell
   cd C:\Users\Faraz\Desktop\kaarigar; .\check-lan-kaarigar.ps1
   ```
2. **Apply the safe firewall rule + Private Wi-Fi profile** (open PowerShell via **Right-click → Run as Administrator**):
   ```powershell
   cd C:\Users\Faraz\Desktop\kaarigar; .\check-lan-kaarigar.ps1 -FixFirewall -SetPrivateProfile
   ```
   *(Or switch Wi-Fi manually in Windows: **Settings → Network & internet → Wi-Fi → [Your Wi-Fi Name] → Network profile type → Private**.)*

---

## 4. Multi-Phone Installation & Verification Procedure

Use this exact checklist when testing with **2 or more Android phones** simultaneously (for example: Phone 1 as Customer, Phone 2 as Worker, Laptop as Admin):

1. **Connect laptop and all Android phones to the same Wi-Fi network** (or your own phone's **Mobile Hotspot** — university/public Wi-Fi often enables *AP/Client Isolation* which blocks phone-to-laptop connections).
2. **Start Kaarigar on the laptop:**
   ```powershell
   cd C:\Users\Faraz\Desktop\kaarigar; .\start-kaarigar.ps1 -BuildApk
   ```
3. **Check LAN & Firewall:**
   ```powershell
   .\check-lan-kaarigar.ps1
   ```
   Confirm zero `[FAIL]` lines and that Wi-Fi profile is `Private` and `Kaarigar API Port 5000` is active.
4. **Install the same `app-release.apk` on all phones:**
   - **USB phone:**
     ```powershell
     & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r C:\Users\Faraz\Desktop\kaarigar\kaarigar-app\build\app\outputs\flutter-apk\app-release.apk
     ```
   - **Other phones (no USB):** Upload `kaarigar-app\build\app\outputs\flutter-apk\app-release.apk` to **Google Drive**, download it on each phone, and tap to install (enable *Install unknown apps* when prompted).
5. **Test `/health` in each phone's Chrome browser first:**
   Open `http://<YOUR_WIFI_IP>:5000/health` on each phone.
   - **Expected:** JSON showing `"status":"ok"`, `"api":"available"`, `"database":"connected"`, `"databaseQuery":"SELECT 1 OK"`.
   - **If the phone browser times out:** Check Firewall + Private profile (Section 3), or switch laptop & phones to a personal Mobile Hotspot (to bypass router AP/Client Isolation).
6. **Launch Kaarigar on each phone:**
   - Tap **Server Connection Diagnostics** on the Login screen to confirm `Connected & Healthy`.
   - Sign in with a Customer account on Phone 1 and a Worker account on Phone 2, and verify real API actions (search workers, create booking, accept booking).

---

## 5. Special Cases

### A. What If Your Wi-Fi Changes (Laptop IP Changes)?
Every Wi-Fi router or hotspot assigns a different IPv4 address.
1. Connect to the new Wi-Fi/hotspot.
2. Run `.\start-kaarigar.ps1` — it will automatically detect the new IP and warn you if your old APK has the old IP.
3. Run `.\start-kaarigar.ps1 -BuildApk` (and reinstall the updated APK on your phones).
4. Make sure the new Wi-Fi network profile is set to **Private**.

### B. Android Emulator on Laptop
Android Emulator maps `10.0.2.2` to laptop `localhost` (which is already the default in `app_constants.dart`), or you can pass your LAN URL directly:
```powershell
cd C:\Users\Faraz\Desktop\kaarigar\kaarigar-app; flutter run
```

### C. Special Case: USB Phone NOT on the Same Wi-Fi Network
If a single phone is connected via USB cable and **cannot** join your laptop's Wi-Fi network, use the fallback `-UseUsbReverse` flag:
```powershell
cd C:\Users\Faraz\Desktop\kaarigar; .\start-kaarigar.ps1 -UseUsbReverse
cd C:\Users\Faraz\Desktop\kaarigar\kaarigar-app; flutter run --dart-define=API_BASE_URL=http://localhost:5000
```
> **Note:** An APK built with `http://localhost:5000` only works while plugged into USB with `adb reverse` active. It is **not** a standalone multi-device APK.

---

## 6. How to Diagnose Server & Database Errors

### From PowerShell
- **Full system check:** `.\check-kaarigar.ps1`
- **Database `SELECT 1` check:** `cd kaarigar-api; node src/utils/checkDb.js` (prints `DB OK` on success)
- **Live API health check:** `Invoke-RestMethod -Uri "http://localhost:5000/health"`
- **Run Prisma migrations (if schema changed):** `cd kaarigar-api; npx prisma migrate deploy`

### Inside the Flutter App (Before Login)
Tap **Server Connection Diagnostics** on the Login screen or Splash offline recovery card. The app distinguishes:
- **Backend not running** (`Connection refused` -> run `.\start-kaarigar.ps1`)
- **Database unavailable** (`HTTP 503 DB_UNAVAILABLE` -> start PostgreSQL)
- **Incorrect / outdated API URL** (`Failed host lookup` / invalid URL -> rebuild with `.\start-kaarigar.ps1 -BuildApk`)
- **Request timeout** (Firewall blocking port `5000`, `Public` Wi-Fi profile, or Wi-Fi Client Isolation)
- **Network unreachable** (phone Wi-Fi disconnected)
- **Unauthorized (`401`)** or **Missing endpoint (`404`)**

---

## 7. Safe Shutdown

```powershell
cd C:\Users\Faraz\Desktop\kaarigar; .\stop-kaarigar.ps1
```
- Stops **only** the Kaarigar backend and local Prisma Postgres processes recorded in `.kaarigar-pids.json` by `start-kaarigar.ps1`.
- Never stops unrelated Node.js projects or your Windows system PostgreSQL service.
