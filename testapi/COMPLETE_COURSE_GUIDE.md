# Dual-App SMS Proxy & Licensing System — Complete Guide (From Build to Testing)

> **For Students & Instructors:** This guide explains the **SMS Proxy & Licensing System** from scratch — starting from creating the Firebase project and configuring the Android Proxy app (`sms_proxy_app`), through License & Admin Management, all the way to testing live SMS delivery from a client app (`testapi`).

---

## 1. System Idea & Architecture

Many apps need to send SMS messages (OTPs, invoices, alerts), but paid SMS APIs can be expensive or unavailable locally.  
Our solution uses **two Flutter apps** connected through **Firebase Realtime Database**:

```text
[ App A: Client App (testapi) ]              [ App B: Proxy Gateway (sms_proxy_app) ]
  │ 1. Link using Gateway Phone Number         │ 1. Device Approved by Admin
  │ 2. Push SMS Request (status: "queued")     │ 2. Listen for "queued" SMS in Real Time
  ▼                                            ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                   Cloud Backend (Firebase Auth + RTDB)                  │
│  • /licenses/{key}         -> Active status, expiry, boundDeviceId,     │
│                               proxyId, allowedPhone                     │
│  • /device_requests/{id}   -> Pending/Approved phone activation requests│
│  • /users/{uid}            -> Admin account & online heartbeat          │
│  • /sms_queue/{proxyId}    -> Queued, processing, sent, failed messages │
└─────────────────────────────────────────────────────────────────────────┘
                                               │
                                               ▼
                                 [ Physical Android SIM Card ]
                                   Sends real SMS via SmsManager
```

### Message Lifecycle
`queued` (pushed by Client) $\rightarrow$ `processing` (claimed atomically by Proxy) $\rightarrow$ `sent` or `failed` (updated by Proxy and displayed live in Client).

---

## 2. Step 1 — Prerequisites, Tools Installation & Firebase Setup (From Scratch)

### A. Required Tools to Download & Install (One-Time on Your PC)
Before creating the project, make sure these tools are installed:

1. **Flutter SDK & Android Studio** (already installed if you run Flutter apps):
   - Verify with: `flutter doctor`
2. **Node.js (LTS)** — *Required to install Firebase CLI*:
   - Download and install from [https://nodejs.org](https://nodejs.org) (choose the **LTS** version).
   - Restart your terminal and verify:
     ```powershell
     node -v
     npm -v
     ```
3. **Firebase CLI (`firebase-tools`)**:
   - Install globally using `npm`:
     ```powershell
     npm install -g firebase-tools
     ```
   - Log in with your Google account (opens your browser):
     ```powershell
     firebase login
     ```
   - Verify:
     ```powershell
     firebase --version
     ```
4. **FlutterFire CLI (`flutterfire_cli`)**:
   - Activate globally using Dart:
     ```powershell
     dart pub global activate flutterfire_cli
     ```
   - **Important on Windows (Add to PATH):** If PowerShell says `flutterfire is not recognized`, add this folder to your Windows **Environment Variables → Path**:
     ```text
     %LOCALAPPDATA%\Pub\Cache\bin
     ```
     (Usually `C:\Users\<YourUsername>\AppData\Local\Pub\Cache\bin`). Then restart your terminal and verify:
     ```powershell
     flutterfire --version
     ```
   - *PowerShell tip:* If `npm` or `firebase` is blocked by execution policy, run:
     ```powershell
     Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
     ```

---

### B. Create & Configure Firebase Project in Firebase Console
*(Free **Spark Plan** is completely enough for Authentication + Realtime Database — no credit card required.)*

1. **Create the Project:**
   - Go to [https://console.firebase.google.com/](https://console.firebase.google.com/) and sign in with your Google account.
   - Click **Create a project** (or **Add project**), enter a project ID (e.g., `app-proxy-sms`), disable Google Analytics if not needed, and click **Create project**.
2. **Enable Authentication (Email/Password):**
   - In the left menu, go to **Build → Authentication → Get started**.
   - Click **Sign-in method** → select **Email/Password** → toggle **Enable** → click **Save**.
   - Go to the **Users** tab → click **Add user** → enter your Admin email (e.g., `proxy01@example.com`) and password → click **Add user**.
   - **Copy the User UID** shown in the table (you will paste it into `firebase_rtdb_seed.json`).
3. **Enable Realtime Database (RTDB):**
   - In the left menu, go to **Build → Realtime Database → Create Database**.
   - Choose your nearest database location → click **Next**.
   - Select **Start in locked mode** → click **Enable**.
   - Note the database URL at the top (e.g., `https://proxy-default-rtdb.firebaseio.com`).

---

### C. Seed Initial Data & Publish Security Rules
1. **Import Initial Data (`sms_proxy_app/firebase_rtdb_seed.json`):**
   - Open `firebase_rtdb_seed.json` and paste the Admin **User UID** under `/users/{uid}` (with `"role": "admin"`, `"isAdmin": true`, `"proxyId": "proxy_01"`) and under `/licenses/LIC-PROXY-0001/assignedUid`.
   - In Firebase Console → **Realtime Database → Data**, click **⋮ (three dots)** → **Import JSON** → select `firebase_rtdb_seed.json`.
2. **Publish Rules (`sms_proxy_app/firebase_rtdb_rules.json`):**
   - In Firebase Console → **Realtime Database → Rules**, replace the rules with the contents of `firebase_rtdb_rules.json` and click **Publish**.

---

## 3. Step 2 — Building & Initializing the Proxy App (`sms_proxy_app`)

### A. Create the Android-Only Project & Add Packages
> **Why Android only?** iOS strictly prohibits apps from silently sending SMS in the background.

```powershell
cd c:\Users\PC\flutterapps
flutter create sms_proxy_app --platforms=android
cd sms_proxy_app
flutter pub add get firebase_core firebase_auth firebase_database device_info_plus permission_handler flutter_background_service connectivity_plus get_storage
```

### B. Connect Flutter to Firebase (`flutterfire configure`)
Run this **after** creating Realtime Database so `databaseURL` is included automatically:
```powershell
flutterfire configure --project=app-proxy-sms --platforms=android --yes
```
This generates:
- `lib/firebase_options.dart` (`DefaultFirebaseOptions.currentPlatform` with `apiKey`, `appId`, `projectId`, `databaseURL`).
- `android/app/google-services.json`.

### C. Initialize Firebase in `main.dart`
Before calling `runApp(...)`, initialize Flutter bindings, `GetStorage`, `Firebase`, and core services:
```dart
WidgetsFlutterBinding.ensureInitialized();
await GetStorage.init();
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

### D. Android Build & Native SMS Setup
1. **`android/app/build.gradle.kts`:** Set `compileSdk = 37` (required by `permission_handler_android`).
2. **`android/app/src/main/AndroidManifest.xml`:** Add permissions:
   - `INTERNET`, `SEND_SMS`, `READ_PHONE_STATE`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `WAKE_LOCK`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
3. **Native Android Channel (`MainActivity.kt`):**
   - Uses a `MethodChannel("com.sms_proxy/sms")` to call Android's built-in `SmsManager` (supporting both single and multipart SMS) and `openWhatsApp` (`wa.me`) for zero-SMS activation requests.

---

## 4. Step 3 — Licensing, Device Approval & Admin Management

### A. Local Persistence (No Re-Prompt on Reopen)
- When a phone is authorized, `LicenseRepository` saves `licenseValid`, `boundDeviceId`, `proxyId`, `licenseKey`, and `expiresAt` in `GetStorage`.
- On every app launch, `AuthLicenseMiddleware` checks that the saved `boundDeviceId` matches the phone and is not expired — if valid, it opens the Gateway screen directly without asking for a license again.

### B. New Client Phone Activation (Zero SMS)
1. Unactivated phones are routed to the **Activation Screen** (`تفعيل بوابة الرسائل`).
2. The user enters **Name** + **Phone Number** (this phone number is used later by client apps to connect) and taps **إرسال طلب التفعيل**:
   - Saves a `pending` request in `/device_requests/{deviceId}`.
   - Opens WhatsApp to notify the Admin (no SMS is sent).
3. The phone listens in real time on `/device_requests/{deviceId}`.

### C. Hidden Admin Mode & Approval
1. Regular users never see any Admin button.
2. On the Activation screen, **long-pressing the title** (`تفعيل بوابة الرسائل`) opens `/login` for the Admin account (`proxy01@example.com`), and activating with Master License `LIC-PROXY-0001` unlocks Admin mode.
3. The Admin sees a **2-tab interface**:
   - **البوابة (Gateway):** Start/stop SMS gateway, counters, and live logs.
   - **الطلبات والتراخيص (Requests & Licenses):**
     - **Requests Tab:** Live list of incoming phone requests (with pending badge). Admin taps **موافقة وتفعيل**, assigns a `proxyId` (e.g., `proxy_02`) and duration (e.g., `365` days), which creates the active license bound to that `deviceId` and `allowedPhone`.
     - **Licenses Tab:** Create new license keys, extend validity by 1 year, unbind a device, or suspend/activate a license.
4. The moment Admin approves a request, the client phone **auto-activates immediately** and opens the Gateway screen.
5. **Live Revocation:** If Admin suspends a license later, the client phone's real-time listener immediately stops the gateway and locks the app.

---

## 5. Step 4 — Gateway Queue Processing (`sms_proxy_app`)

When the user taps **تشغيل البوابة**:
1. Requests runtime `SMS`, `Phone`, and `Notifications` permissions.
2. Sets `online: true` on `/users/{uid}`, starts a 30-second heartbeat, and registers `onDisconnect()` so Firebase marks it offline if power or internet drops.
3. Listens to `/sms_queue/{proxyId}` where `status == "queued"`:
   - **Atomic Claim (`runTransaction`):** Changes `status` from `queued` to `processing` so an SMS is **never sent twice**.
   - **Send SMS:** Invokes native `SmsManager` via `SmsSenderService`.
   - **Update Status:** Writes `sent` (or `failed` with error message) back to Firebase.
   - **Rate Limit:** Waits **1.5 seconds** between messages to avoid carrier throttling.

---

## 6. Step 5 — Testing the Proxy from `testapi` (Client App)

In `testapi`, we added a dedicated `/sms-client` test page without disturbing any existing features:

1. **Firebase Initialization (`testapi/lib/main.dart`):**
   - Added `firebase_core`, `firebase_auth`, `firebase_database` to `pubspec.yaml` and initialized Firebase with the same `app-proxy-sms` `FirebaseOptions`.
2. **One-Step Phone-Number Linking (`SmsClientRepository`):**
   - No email/password login or manual `proxyId` is needed in `testapi`.
   - On first open, enter **only the gateway's phone number** (e.g., `770000001` or `+967770000001`).
   - `connectByPhone()` normalizes the number, finds the matching active license (`allowedPhone`) in `/licenses`, retrieves its `proxyId`, and saves it locally in `GetStorage`.
3. **End-to-End Test:**
   - Run `sms_proxy_app` on a physical Android phone with an active SIM and tap **تشغيل البوابة**.
   - Run `testapi` on another device/emulator (`flutter run`), open `/sms-client`, link with the gateway phone number, enter a recipient number + message, and tap **إرسال الرسالة**.
   - Watch the status update live in `testapi`: `queued` → `processing` → `sent`, and verify the SMS arrives on the recipient phone!

---

## 7. Quick Troubleshooting

| Issue | Cause | Fix |
| :--- | :--- | :--- |
| `Permission denied` in Firebase logs | RTDB rules not published | Paste `firebase_rtdb_rules.json` into Firebase Console → Realtime Database → Rules → **Publish**. |
| `compileSdk` Gradle error | `permission_handler_android` needs SDK 37 | Set `compileSdk = 37` in `sms_proxy_app/android/app/build.gradle.kts`. |
| Admin login says user not found | Wrong UID under `/users` in RTDB | Match the UID from Authentication → Users in `firebase_rtdb_seed.json` and re-import. |
| `testapi` says no active gateway | `allowedPhone` mismatch or license suspended | Check `allowedPhone` and `status: "active"` in Admin → **الرموز**. |
| SMS stays `queued` | Gateway not started or `proxyId` mismatch | Tap **تشغيل البوابة** on `sms_proxy_app` and grant SMS/Phone permissions. |
