# CZ Connect

A voice and video calling app built with **Flutter**, **Node.js**, **WebRTC** and **Firebase**.
The UI follows the C-Zentrix website: primary blue `#526CFE`, navy `#0A0F29`, 8px rounded buttons.

## What it does

- Splash, onboarding (3 pages, shown once), Google login, Home (contacts), Profile, Settings with Logout.
- User A taps the voice or video button next to user B.
- B gets a push notification. Tapping it opens the app on the **Accept / Reject** screen.
- After Accept, audio and video go directly between the two phones (WebRTC).
- During the call: mic on/off, camera on/off (switch between voice and video), speaker, flip camera, end call.

## Project layout

```
app/        Flutter app (Dart)
server/     Node.js WebSocket signalling + notification server (one file: index.js, `ws` package)
firebase/   Firestore security rules
docs/       CODE_EXPLANATION.md - line by line explanation + interview Q&A
```

## How it works (short)

```
Phone A ──WebSocket──> Node server ──WebSocket──> Phone B   (JSON: call / accept / offer / answer / ice)
                         └── Firebase Cloud Messaging ──> Phone B notification (when app is closed)
Phone A <════════════ WebRTC audio/video (direct) ════════════> Phone B
```

## Network and background handling
- **No internet / server unreachable:** live status (Ready / Connecting / No internet); calls are not started without a connection; the WebSocket reconnects every 3 s and immediately when the network returns.
- **Wi-Fi <-> mobile data or weak network during a call:** "Reconnecting" label, ICE restart on the new network, WebRTC adapts the bitrate (capture 640x480, 24 fps); the call ends cleanly if not recovered in 20 s.
- **App minimized during a call:** camera turns off and the other person sees "Camera is off"; the mic keeps working (Android foreground service "Call in progress", iOS audio background mode); the camera comes back when the app reopens.
- **Notifications:** delivered when the app is closed, in background or open; expire after 30 s so an old notification never opens a dead call; duplicates (socket + push) are ignored.
- **Edge cases:** busy, no answer (30 s), reject, accept after the caller hung up, permission refused, mute indicator.

## Documentation
- `docs/CZ_Connect_Calling_Internals_English_Hinglish.pdf` - how the call, notifications, internet and background handling work (no UI).
- `docs/CZ_Connect_Code_Explanation_English_Hinglish.pdf` - every file, line by line: what, why, how.

## Setup

### 1. Firebase
1. Create a Firebase project and enable **Authentication → Google**.
2. Create **Firestore** and publish `firebase/firestore.rules`.
3. Add an Android app (`com.czconnect.czentrix_call`) with your debug SHA-1, and put `google-services.json` in `app/android/app/`.
4. Add an iOS app (`com.czconnect.czentrixCall`), and put `GoogleService-Info.plist` in `app/ios/Runner/`.
5. For iOS push notifications, upload an APNs key in Project settings → Cloud Messaging (needs a paid Apple Developer Program account; without it iOS still receives calls while the app is open).
6. Project settings → Service accounts → **Generate new private key**. Keep the file **outside the repo**.

### 2. Server
```bash
cd server
cp .env.example .env      # set GOOGLE_APPLICATION_CREDENTIALS to the key file path
npm install
npm start                 # http://localhost:3000
```

### Deploy the server on Render
1. Render → **New → Blueprint** → pick this repo (it reads `render.yaml`: free Node web service, root `server/`).
2. In the service → **Environment → Secret Files** → add `serviceAccountKey.json` with the Firebase key content.
3. After deploy the URL is `https://<name>.onrender.com`; the app uses `wss://<name>.onrender.com`.
   The free plan sleeps after 15 minutes without traffic; the first connection then takes about a minute.

### 3. App
```bash
cd app
cp .env.example .env      # SERVER_URL = ws://<your computer IP>:3000
flutter pub get
flutter run
```
Sign in on two phones with two Google accounts, then call from one to the other.

## Security

- `.env`, the service account key, `google-services.json` and `GoogleService-Info.plist` are git-ignored.
- The first WebSocket message is a Firebase ID token, and the server checks it with `verifyIdToken` (bad token → closed with code 4001). Without a valid login nobody can connect.
- The server takes the caller's id and name from the verified token, not from the app, so nobody can pretend to be someone else.
- Firestore rules: a user can only write their own profile. Push tokens are in a private `tokens` collection that only the owner (and the server) can read.

## Notes

- Uses Google's public STUN server. Calls between very strict networks (some mobile data / office Wi-Fi) also need a TURN server. Add it to `iceServers` in `call_service.dart`.
