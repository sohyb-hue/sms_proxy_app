# Professional Architecture & Implementation Plan: Dual-App Flutter SMS Proxy System

## 1. System Overview
This system consists of two Flutter applications connected via **Firebase Authentication** and **Firebase Realtime Database (RTDB)**, protected by a **centralized Licensing System** required for anyone who downloads either app.

- **App A (Client / Sender App):** Used by customers/operators to compose SMS messages, view delivery statuses in real time, and manage their account/license.
- **App B (SMS Proxy / Gateway App):** Runs on a dedicated physical Android device with an active SIM card. It listens for queued SMS requests in Firebase, sends them via the device's cellular network, and syncs the delivery status back to Firebase in real time.
- **Licensing Gate (Mandatory for Both Apps):** No user can access core features (sending or proxying SMS) without an active, validated license key bound to their account and/or device.

---

## 2. High-Level Architecture Diagram

```text
[ App A: Client App ]                         [ App B: Proxy App (Android + SIM) ]
  │  1. Firebase Auth Login                     │  1. Firebase Auth Login
  │  2. Verify License (Active & Valid)         │  2. Verify License (Active & Valid)
  │  3. Push SMS Request (status: "queued")     │  3. Real-time Listener on /sms_queue
  ▼                                             ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                    Firebase Backend (Auth + RTDB)                       │
│  • /licenses/{licenseKey}   (status, tier, expiresAt, boundDeviceId)    │
│  • /users/{uid}             (role, licenseKey, assignedProxyId)         │
│  • /sms_queue/{proxyId}/{msgId}  (to, body, status, timestamps, error)  │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Firebase Data Structure (Realtime Database)

```json
{
  "licenses": {
    "LIC-XXXX-YYYY-ZZZZ": {
      "status": "active",
      "type": "both",
      "assignedUid": "uid_12345",
      "boundDeviceId": "android_id_abc",
      "maxDevices": 1,
      "expiresAt": 1798761600000,
      "createdAt": 1767225600000
    }
  },
  "users": {
    "uid_12345": {
      "email": "user@example.com",
      "role": "client",
      "licenseKey": "LIC-XXXX-YYYY-ZZZZ",
      "assignedProxyId": "proxy_01",
      "isActive": true
    },
    "uid_proxy_01": {
      "email": "proxy01@example.com",
      "role": "proxy",
      "licenseKey": "LIC-AAAA-BBBB-CCCC",
      "proxyId": "proxy_01",
      "online": true,
      "lastHeartbeat": 1767225900000
    }
  },
  "sms_queue": {
    "proxy_01": {
      "msg_001": {
        "senderUid": "uid_12345",
        "to": "+447700900077",
        "body": "Your verification code is 482910",
        "status": "queued",
        "error": null,
        "createdAt": 1767225901000,
        "updatedAt": 1767225901000
      }
    }
  }
}
```

### Message Lifecycle States
`queued` $\rightarrow$ `processing` $\rightarrow$ `sent` (or `failed` with an error reason) $\rightarrow$ `delivered` (optional, if carrier reports delivery).

---

## 4. Licensing System Design (Mandatory for Both Apps)

To ensure that **anyone who downloads either app must hold a valid license**:

1. **App Startup & Auth Flow**
   - User opens App A or App B.
   - User signs in via **Firebase Authentication** (Email/Password or Google).
   - App checks `/users/{uid}/licenseKey`.
   - If missing or invalid, the user is redirected to a **License Activation Screen** (cannot navigate past it).

2. **License Validation Checks (Server-Side / Rules + Cloud Function Recommended)**
   - **Existence:** Key exists in `/licenses`.
   - **Status:** `status == "active"` (supports `revoked`, `suspended`, `expired`).
   - **Expiration:** `currentTime < expiresAt`.
   - **App Scope:** `type` matches the app (`"client"`, `"proxy"`, or `"both"`).
   - **Device Binding:** On activation, record a unique device identifier (`device_info_plus` / Android ID) in `boundDeviceId` to prevent unauthorized key sharing across multiple phones.

3. **Runtime Revocation**
   - Both apps keep a real-time listener on `/licenses/{licenseKey}/status`.
   - If an admin suspends or revokes a license, the app immediately locks out and stops sending/listening for SMS.

4. **Best Practice:** Use a **Firebase Cloud Function** (`activateLicense`) to bind the key and device ID atomically so users cannot tamper with the `licenses` node directly from the client.

---

## 5. Firebase Security Rules (Blueprint)

```json
{
  "rules": {
    "licenses": {
      "$licenseKey": {
        ".read": "auth != null && data.child('assignedUid').val() === auth.uid",
        ".write": false
      }
    },
    "users": {
      "$uid": {
        ".read": "auth != null && auth.uid === $uid",
        ".write": "auth != null && auth.uid === $uid && !newData.hasChild('role') && !newData.hasChild('licenseKey')"
      }
    },
    "sms_queue": {
      "$proxyId": {
        ".read": "auth != null && root.child('users/' + auth.uid + '/role').val() === 'proxy' && root.child('users/' + auth.uid + '/proxyId').val() === $proxyId",
        "$msgId": {
          ".read": "auth != null && data.child('senderUid').val() === auth.uid",
          ".write": "auth != null && (root.child('users/' + auth.uid + '/role').val() === 'proxy' || (newData.child('senderUid').val() === auth.uid && newData.child('status').val() === 'queued'))"
        }
      }
    }
  }
}
```
> *Note: In production, add a check verifying that the user's linked license is `active` and not expired, or route writes through Cloud Functions.*

---

## 6. App-by-App Implementation Plan

### App A: Client / Sender App
- **Core Screens:** Login/Register, License Activation, Send SMS Dashboard, Message History & Real-Time Status, Settings/License Info.
- **Key Features:**
  - Compose single or batch SMS messages.
  - Listen to `sms_queue/{assignedProxyId}` filtered by `senderUid` to show live status badges (`queued`, `processing`, `sent`, `failed`).
  - Display Proxy online/offline indicator based on `lastHeartbeat`.
- **Recommended Packages:**
  - `firebase_core`, `firebase_auth`, `firebase_database`
  - `device_info_plus` (for device binding)
  - `flutter_riverpod` or `flutter_bloc` (state management)

### App B: SMS Proxy App (Android Dedicated)
- **Core Screens:** Login, License Activation, Gateway Control Dashboard (Start/Stop Service, SIM info, Queue count, Live logs).
- **Key Features:**
  - Requests runtime permissions: `SEND_SMS`, `READ_PHONE_STATE`, `POST_NOTIFICATIONS`, and requests battery optimization exemption.
  - Runs a **Foreground Service** (with persistent notification) so Android does not kill the Firebase listener when the screen is off.
  - Listens for new entries where `status == "queued"`:
    1. Immediately updates status to `processing` (prevents duplicate sends).
    2. Sends SMS via Android `SmsManager` (or a Flutter SMS plugin).
    3. Updates status to `sent` or `failed` with timestamp and error message.
  - Sends a heartbeat timestamp to `/users/{uid}/lastHeartbeat` every 30–60 seconds.
- **Recommended Packages:**
  - `firebase_core`, `firebase_auth`, `firebase_database`
  - `permission_handler`, `device_info_plus`
  - `flutter_background_service` (for reliable foreground execution)
  - Native Android MethodChannel (recommended for maximum reliability with `SmsManager` and delivery broadcast receivers) or a maintained SMS plugin.

---

## 7. Phased Development Roadmap

1. **Phase 1: Firebase & Licensing Foundation**
   - Create Firebase project, enable Auth (Email/Password) and Realtime Database.
   - Define JSON schema and deploy Security Rules.
   - Build a simple Cloud Function (or admin script) to generate and activate license keys.

2. **Phase 2: Shared Core Logic**
   - Build the Auth Service, Device ID helper, and real-time License Gate widget (reusable across both apps).

3. **Phase 3: App B (SMS Proxy App)**
   - Implement Android permissions + Foreground Service.
   - Connect real-time queue listener + `SmsManager` sending + status sync + heartbeat.
   - Test on a real Android device with an active SIM.

4. **Phase 4: App A (Client App)**
   - Build message composer, real-time history/status list, and proxy online indicator.
   - Verify end-to-end delivery from App A $\rightarrow$ Firebase $\rightarrow$ App B $\rightarrow$ Recipient $\rightarrow$ status back to App A.

5. **Phase 5: Hardening & Deployment**
   - Test license expiration, revocation, duplicate-send prevention, and offline recovery.
   - Add rate limiting on App B (e.g., delay between SMS messages to avoid carrier throttling).
   - Build signed APKs/AABs for distribution.

---

## 8. Important Platform & Compliance Notes
- **Android Only for Proxy:** iOS strictly prohibits apps from silently sending SMS in the background. App A can run on both Android and iOS, while **App B must run on Android**.
- **Google Play Store Policy:** Apps requesting `SEND_SMS` face strict Google Play review. If distributing privately (side-loading APK for licensed clients), this restriction does not apply.
- **Carrier Limits:** Physical SIM cards have daily/per-minute SMS limits; implement a small queue delay (e.g., 1–3 seconds per message) in App B.