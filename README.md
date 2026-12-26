# SMS Proxy & Licensing System (Dual-App Flutter Solution)

A dual-app Flutter solution that turns any Android phone with an active SIM card into a remote **SMS Gateway**, controlled by a centralized **Device Approval & Licensing System** on Firebase Realtime Database.

---

## Repository Structure

```text
sms-proxy/
├── sms_proxy_app/   # App B: Android SMS Proxy Gateway + Hidden Admin License Manager
└── testapi/         # App A: Client Sender App (connects by gateway phone number)
```

### 1. `sms_proxy_app` — SMS Proxy Gateway & Admin Manager (Android)
- **Native SMS Sending (`MainActivity.kt`):** Uses Android's built-in `SmsManager` via a `MethodChannel` (supports single and multipart SMS) plus a WhatsApp launcher for zero-SMS activation requests.
- **Device Activation & Licensing:**
  - New phones submit an activation request (`/device_requests/{deviceId}`) and notify the admin via WhatsApp.
  - Once approved by the admin, the phone auto-activates in real time and persists authorization locally (`GetStorage`) so it does not ask again on reopen.
  - Supports real-time license revocation.
- **Hidden Admin Mode:**
  - Long-pressing the activation screen title opens Admin login; activating with the Master License (`LIC-PROXY-0001`) unlocks a 2-tab Admin interface (**البوابة** + **الطلبات والتراخيص**) to approve/suspend devices, assign `proxyId`s, and create/extend/unbind license keys.
- **Duplicate-Safe Queue:**
  - Listens to `/sms_queue/{proxyId}` for `queued` messages, claims each atomically with a Firebase RTDB `runTransaction` (`queued` → `processing`), sends via SIM, updates status (`sent` / `failed`), and enforces a 1.5s delay between sends.
  - Maintains a 30s online heartbeat with `onDisconnect()`.

### 2. `testapi` — Client Sender App
- **One-Step Gateway Linking:** Connects to an active proxy by entering only the **gateway's phone number** (`allowedPhone` lookup in `/licenses`), saving `proxyId` locally.
- **Real-Time Delivery Tracking:** Pushes SMS requests to `/sms_queue/{proxyId}` and streams live status updates (`queued` → `processing` → `sent` / `failed`).
- **Global Connectivity Monitor:** Includes `NetworkService` + `GlobalConnectionBanner` across all screens.

---

## Tech Stack

- **Framework:** Flutter & Dart (GetX state management, routing, and middleware)
- **Backend:** Firebase Authentication & Firebase Realtime Database
- **Local Storage:** `get_storage` (with `drift` / `hive_flutter` examples in `testapi`)
- **Native Android:** Kotlin `MethodChannel` (`SmsManager`), `device_info_plus`, `permission_handler`, `connectivity_plus`

---

## Quick Start

### 1. Firebase Setup
1. Create a Firebase project and enable **Authentication (Email/Password)** and **Realtime Database**.
2. Import `sms_proxy_app/firebase_rtdb_seed.json` (with your Admin UID under `/users` and `/licenses/LIC-PROXY-0001/assignedUid`).
3. Publish `sms_proxy_app/firebase_rtdb_rules.json` under **Realtime Database → Rules**.
4. Run `flutterfire configure --platforms=android` inside `sms_proxy_app`.

### 2. Run the Proxy Gateway (`sms_proxy_app`)
```powershell
cd sms_proxy_app
flutter pub get
flutter run
```
- **Admin Phone:** Long-press the title on the activation screen → sign in → activate `LIC-PROXY-0001`.
- **Client Gateway Phone:** Enter Name & Phone Number → tap **إرسال طلب التفعيل** → approve from Admin phone → tap **تشغيل البوابة**.

### 3. Run the Client App (`testapi`)
```powershell
cd testapi
flutter pub get
flutter run
```
- Enter the gateway's phone number → tap **حفظ والربط بالبوابة** → send an SMS and watch the live status update from `queued` → `processing` → `sent`.
