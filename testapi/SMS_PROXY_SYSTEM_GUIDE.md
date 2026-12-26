# Dual-App SMS Proxy & Licensing System — Complete Guide

This document summarizes the complete architecture, implementation, database structure, security rules, and step-by-step setup for the **SMS Proxy Gateway (`sms_proxy_app`)** and **Client Sender (`testapi`)**.

---

## 1. System Overview

The system turns any dedicated Android phone with an active SIM card into a remote SMS Gateway, controlled by a centralized **Licensing & Device Approval System** and consumed by any client app using only the gateway's **phone number**.

- **App A — Client App (`c:\Users\PC\flutterapps\testapi`)**:
  - Connects to an active gateway using **only the gateway's phone number** (e.g., `770000001` or `+967770000001`).
  - Pushes SMS requests to the gateway's queue and monitors real-time delivery status (`queued` → `processing` → `sent` / `failed`).
- **App B — SMS Proxy / Gateway App (`c:\Users\PC\flutterapps\sms_proxy_app`)**:
  - **Client Devices**: Request activation from the portal + WhatsApp (zero SMS used), auto-activate in real time once approved, save authorization locally, and send queued SMS messages via native Android `SmsManager`.
  - **Admin Device**: Identified by the first Admin account + Master License (`LIC-PROXY-0001`). Unlocks a hidden 2-tab interface (**البوابة** + **الطلبات والتراخيص**) to approve/suspend devices, assign `proxyId`, and create/extend/unbind license keys.

---

## 2. Packages & Native Configuration

### `sms_proxy_app` (`pubspec.yaml`)
- `get`, `get_storage` — State management, routing, and persistent local license/device storage
- `firebase_core`, `firebase_auth`, `firebase_database` — Authentication & Realtime Database
- `device_info_plus` — Stable Android device ID (`DeviceService`) for device binding
- `permission_handler` — Runtime `SMS`, `Phone`, and `Notifications` permissions
- `connectivity_plus` — Global internet reachability monitoring (`NetworkService`)
- `flutter_background_service` — Background service support

### Android Configuration (`sms_proxy_app`)
- **`android/app/build.gradle.kts`**: `compileSdk = 37` (required by `permission_handler_android`).
- **`android/app/src/main/AndroidManifest.xml`**:
  - `INTERNET`, `SEND_SMS`, `READ_PHONE_STATE`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `WAKE_LOCK`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
- **`android/app/src/main/kotlin/com/example/sms_proxy_app/MainActivity.kt`**:
  - `MethodChannel("com.sms_proxy/sms")`:
    - `sendSms`: Sends single or multipart SMS via Android's built-in `SmsManager`.
    - `openWhatsApp`: Opens WhatsApp (`wa.me`) to send activation requests to Admin without using SMS.

### `testapi` (`pubspec.yaml`)
- Added `firebase_core`, `firebase_auth`, `firebase_database` alongside existing `get`, `get_storage`, `dio`, `drift`, `hive_flutter`, and `connectivity_plus`.

---

## 3. Firebase Realtime Database Structure & Rules

### Data Structure (`sms_proxy_app/firebase_rtdb_seed.json`)
```json
{
  "licenses": {
    "LIC-PROXY-0001": {
      "status": "active",
      "type": "proxy",
      "isAdmin": true,
      "proxyId": "proxy_01",
      "customerName": "الإدارة الرئيسية",
      "allowedPhone": "+967770000001",
      "assignedUid": "nn4W5XYkgEP66Qfmm32yhUF0jCj2",
      "boundDeviceId": "",
      "maxDevices": 1,
      "expiresAt": 1893456000000,
      "createdAt": 1766000000000
    }
  },
  "users": {
    "nn4W5XYkgEP66Qfmm32yhUF0jCj2": {
      "email": "proxy01@example.com",
      "role": "admin",
      "isAdmin": true,
      "licenseKey": "LIC-PROXY-0001",
      "proxyId": "proxy_01",
      "online": false,
      "lastHeartbeat": 0
    }
  },
  "device_requests": {},
  "sms_queue": {
    "proxy_01": {}
  }
}
```

### Security Rules (`sms_proxy_app/firebase_rtdb_rules.json`)
```json
{
  "rules": {
    "licenses": {
      ".read": true,
      "$licenseKey": {
        ".write": true
      }
    },
    "device_requests": {
      ".read": true,
      "$deviceId": {
        ".read": true,
        ".write": true
      }
    },
    "users": {
      "$uid": {
        ".read": "auth != null && (auth.uid === $uid || root.child('users/' + auth.uid + '/role').val() === 'admin')",
        ".write": "auth != null && (auth.uid === $uid || root.child('users/' + auth.uid + '/role').val() === 'admin')"
      }
    },
    "sms_queue": {
      "$proxyId": {
        ".read": true,
        ".write": true
      }
    }
  }
}
```

---

## 4. Project File Map

### `sms_proxy_app/lib/`
- **`main.dart`**: Initializes `GetStorage`, `Firebase`, `NetworkService`, `DeviceService`, `SmsSenderService`, `AuthRepository`, `LicenseRepository`, and wraps all routes with `GlobalConnectionBanner`.
- **`core/constants/firebase_paths.dart`**: Centralized paths (`licenses`, `users`, `device_requests`, `sms_queue`).
- **`core/network/network_service.dart`** & **`core/widgets/global_connection_banner.dart`**: App-wide connectivity + reachability banner.
- **`core/services/device_service.dart`**: Reads and sanitizes Android device ID & model.
- **`core/services/sms_sender_service.dart`**: Calls native `sendSms` and `openWhatsApp`.
- **`features/auth/`**:
  - `data/auth_repository.dart`, `presentation/auth_controller.dart`, `presentation/login_screen.dart` — Hidden Admin login (accessed by **long-pressing** the title on the Activation screen).
- **`features/license/`**:
  - `data/license_model.dart` — `LicenseModel` & `DeviceRequestModel`.
  - `data/license_repository.dart` — Local persistence (`boundDeviceId`, `proxyId`, `licenseKey`, `expiresAt`, `isAdmin`, `licenseValid`), device request submission, real-time approval stream (`watchCurrentDeviceRequest`), license validation, and revocation stream (`watchLicenseStatus`).
  - `data/license_admin_repository.dart` — Real-time `watchDeviceRequests()`, `approveDeviceRequest()`, `updateDeviceStatus()`, `createLicense()`, `extendLicense()`, `clearLicenseDevice()`, `updateLicenseStatus()`.
  - `presentation/license_controller.dart` & `license_screen.dart` — Arabic-only activation & request UI (no technical terms like "Firebase" or "Proxy").
  - `presentation/license_admin_controller.dart` & `license_admin_screen.dart` — Admin dashboard with live pending badge.
- **`features/gateway/`**:
  - `data/sms_message_model.dart` & `data/gateway_repository.dart` — RTDB queue listener (`status == "queued"`), atomic `runTransaction` claim (`queued` → `processing`) to prevent duplicate sends, `markSent`/`markFailed`, and 30s heartbeat + `onDisconnect()`.
  - `presentation/gateway_controller.dart` & `gateway_screen.dart` — Gateway start/stop, permission requests, 1.5s rate limit, live logs, and 2-tab Admin shell when `isAdmin == true`.
- **`routes/`**:
  - `auth_license_middleware.dart` & `app_pages.dart` — Redirects unactivated phones to `/license` and lets authorized phones open `/gateway` directly on subsequent launches.

### `testapi/lib/` (SMS Client Addition)
- **`features/sms_client/data/sms_client_model.dart`**: Message model.
- **`features/sms_client/data/sms_client_repository.dart`**: `connectByPhone(phone)` (matches normalized `allowedPhone` in `/licenses`, saves `proxyId` + `proxyPhone` in `GetStorage`), `sendSmsRequest()`, and `watchMyMessages()`.
- **`features/sms_client/presentation/sms_client_controller.dart`** & **`sms_client_screen.dart`**: One-step phone-number setup + SMS composer + live status list.
- **`main.dart`** & **`routes/app_pages.dart`**: Initializes Firebase (`app-proxy-sms`) and registers `/sms-client` without removing any existing `testapi` features.

---

## 5. Step-by-Step Setup & Deployment Checklist

### Step 1: Firebase Console Setup
1. Open project **`app-proxy-sms`** in [Firebase Console](https://console.firebase.google.com/).
2. **Authentication → Sign-in method**: Enable **Email/Password** and create the Admin user (`proxy01@example.com`), copying its UID (e.g., `nn4W5XYkgEP66Qfmm32yhUF0jCj2`).
3. **Realtime Database → Data**:
   - Ensure `sms_proxy_app/firebase_rtdb_seed.json` has that UID under `/users` and `/licenses/LIC-PROXY-0001/assignedUid`.
   - Click **⋮ → Import JSON** and import `firebase_rtdb_seed.json`.
4. **Realtime Database → Rules**:
   - Paste `sms_proxy_app/firebase_rtdb_rules.json` and click **Publish**.

### Step 2: Configure & Run `sms_proxy_app` (Admin Phone)
1. Ensure `firebase_options.dart` and `google-services.json` are generated:
   ```powershell
   cd c:\Users\PC\flutterapps\sms_proxy_app
   flutterfire configure --project=app-proxy-sms --platforms=android --yes
   ```
2. Run on your Admin Android phone:
   ```powershell
   flutter run
   ```
3. On the **تفعيل بوابة الرسائل** screen, **long-press the title** (`تفعيل بوابة الرسائل`) to open Admin login → sign in with `proxy01@example.com` → enter `LIC-PROXY-0001` (or auto-activate).
4. You now have the 2-tab Admin view (**البوابة** and **الطلبات والتراخيص**).

### Step 3: Activate a New Client Gateway Phone (`sms_proxy_app`)
1. Install `sms_proxy_app` on the new Android phone (with an active SIM).
2. Enter the **Name** and **Phone Number** (this phone number is what `testapi` will use to connect) and tap **إرسال طلب التفعيل** (optionally sends a WhatsApp message to Admin).
3. On the Admin phone → **الطلبات والتراخيص** tab → tap **موافقة وتفعيل** → assign a `proxyId` (e.g. `proxy_02`) and duration (e.g. `365` days).
4. The client phone **auto-activates immediately**, saves authorization locally (never asks again on reopen), and opens the Gateway screen.
5. Tap **تشغيل البوابة** and grant SMS & Phone permissions.

### Step 4: Send SMS from `testapi` (Client App)
1. Run `testapi`:
   ```powershell
   cd c:\Users\PC\flutterapps\testapi
   flutter pub get
   flutter run
   ```
2. On the SMS Client screen, enter the **gateway phone number** (e.g., `770000001` or `+967770000001`) and tap **حفظ والربط بالبوابة**.
3. Enter any recipient phone number + message and tap **إرسال الرسالة**.
4. Watch the status update in real time (`queued` → `processing` → `sent`) as the proxy phone delivers the SMS.

---

## 6. How Everything Works Step-by-Step (Runtime Workflows)

### Workflow A: App Startup & Local Persistence (`sms_proxy_app`)
1. `main.dart` initializes `GetStorage`, `Firebase`, `NetworkService`, `DeviceService` (reads & sanitizes Android `deviceId`), `SmsSenderService`, `AuthRepository`, and `LicenseRepository`.
2. `AppPages.initial` targets `/gateway`, guarded by `AuthLicenseMiddleware`.
3. `AuthLicenseMiddleware` checks `LicenseRepository.isLocallyMarkedValid`:
   - Verifies `licenseValid == true`, `boundDeviceId == currentDeviceId`, `proxyId` is non-empty, and `now < expiresAt`.
   - **If valid**: opens `/gateway` immediately **without asking for the license again**.
   - **If not valid**: redirects to `/license` (**تفعيل بوابة الرسائل**).

### Workflow B: New Client Phone Activation (Zero SMS Used)
1. User opens `sms_proxy_app` on a new phone → sees `/license`.
2. `LicenseController` starts a real-time listener on `/device_requests/{deviceId}`.
3. User enters **Name** + **Phone Number** (this phone number is later used by `testapi` to connect) and taps **إرسال طلب التفعيل**:
   - Writes `{ deviceId, deviceModel, customerName, customerPhone, status: "pending", ... }` to `/device_requests/{deviceId}`.
   - Opens WhatsApp (`wa.me`) to the Admin's number (`+967770000001`) with a pre-filled Arabic request message (no SMS is sent).
4. Meanwhile, the Admin phone receives the request **live** in the **الطلبات والتراخيص** tab (with a pending count badge).
5. Admin taps **موافقة وتفعيل**, enters `proxyId` (e.g. `proxy_02`) and duration (e.g. `365` days):
   - Updates `/device_requests/{deviceId}` to `status: "approved"`, `proxyId`, `licenseKey`, `expiresAt`.
   - Creates `/licenses/{generatedKey}` with `status: "active"`, `boundDeviceId: deviceId`, `allowedPhone: customerPhone`, `proxyId`.
6. The client phone's real-time listener detects `status == "approved"`, saves all credentials locally in `GetStorage`, and **automatically navigates to `/gateway`**.

### Workflow C: Hidden Admin Mode
1. Regular users never see any Admin button.
2. On `/license`, **long-pressing the AppBar title** (`تفعيل بوابة الرسائل`) opens `/login`.
3. Signing in with the first Admin user (`proxy01@example.com`, `role: "admin"`) and/or activating with Master License `LIC-PROXY-0001` (`isAdmin: true`) sets `isAdmin = true`.
4. `GatewayScreen` detects `isAdmin == true` and renders the 2-tab Admin shell:
   - **Tab 1 — البوابة**: Start/stop gateway, counters, and live SMS logs.
   - **Tab 2 — الطلبات والتراخيص**: Live device requests list (Approve / Suspend) + Licenses list (Create new key, Extend 1 year, Unbind device, Activate/Suspend).

### Workflow D: Sending SMS End-to-End (`testapi` → Firebase → `sms_proxy_app` → SIM)
1. **In `testapi` (`/sms-client`)**:
   - First time: user enters the gateway's **phone number** (e.g. `770000001`). `SmsClientRepository.connectByPhone()` normalizes the number, finds the matching active license in `/licenses`, and saves `proxyId` + `proxyPhone` in `GetStorage`.
   - User enters recipient number + message and taps **إرسال الرسالة**.
   - `testapi` pushes `{ senderUid, to, body, status: "queued", createdAt, updatedAt }` to `/sms_queue/{proxyId}/{msgId}`.
2. **In `sms_proxy_app` (`/gateway`)**:
   - User taps **تشغيل البوابة** (requests `SMS`, `Phone`, and `Notifications` permissions).
   - `GatewayRepository` watches `/sms_queue/{proxyId}` where `status == "queued"`.
   - For each new message, `claimMessage()` runs an **atomic RTDB transaction** (`queued` → `processing`) so a message can never be sent twice.
   - `SmsSenderService.sendSms()` calls native Android `SmsManager` (`MainActivity.kt`) to send the SMS via the phone's SIM card.
   - Updates Firebase to `status: "sent"` (or `status: "failed"` with `error`), then waits **1.5 seconds** before the next message to respect carrier limits.
3. **Live Feedback in `testapi`**:
   - `watchMyMessages(proxyId)` streams changes back to `testapi` immediately (`queued` → `processing` → `sent` / `failed`).

### Workflow E: Revocation & Offline Protection
- **Live Revocation**: `GatewayController` listens to `/licenses/{licenseKey}/status`. If Admin suspends a license or device, `GatewayController` stops the gateway, clears local validation, and returns the phone to `/license`.
- **Network Monitoring**: `NetworkService` + `GlobalConnectionBanner` in both apps monitor connectivity and show an offline bar whenever internet access drops.

---

## 7. Quick Troubleshooting

| Issue | Cause | Fix |
| :--- | :--- | :--- |
| `Permission denied` on `/device_requests` or `/licenses` | Old RTDB rules in Firebase Console | Copy `sms_proxy_app/firebase_rtdb_rules.json` into Firebase Console → Realtime Database → Rules → **Publish**. |
| Admin login says user data not found | `/users/{uid}` missing or wrong UID in RTDB | Verify UID in Firebase Auth matches the key under `/users/` in RTDB (re-import `firebase_rtdb_seed.json`). |
| `testapi` says no active gateway for phone | `allowedPhone` in `/licenses/{key}` doesn't match or `status != "active"` | Check the license in Admin tab → **الرموز** and ensure `allowedPhone` matches the phone number entered. |
| SMS stays `queued` | Gateway not started on proxy phone or `proxyId` mismatch | Tap **تشغيل البوابة** on `sms_proxy_app` and verify `proxyId` matches. |

