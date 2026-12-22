# Architecture & Design Decisions

This document records the team's answers to the open questions from the handoff brief so beginners and reviewers can see *why* each choice was made.

## 1. Framework: Flutter (Dart)
**Decision:** Flutter (single codebase for Android, iOS, and Web).
**Reason:**
- Flutter 3.41.6, Android SDK, and Chrome were already ready on the development machine.
- One codebase runs on Android, iOS, and Web, making it easy to demo the **Survivor app** and **Rescuer view** side-by-side in two browser tabs or on two phones.
- Strong, beginner-friendly packages for maps (`flutter_map`), GPS (`geolocator`), on-device STT (`speech_to_text`), TTS (`flutter_tts`), audio recording (`record`), and Firestore (`cloud_firestore`).

## 2. Offline Speech-to-Text (English + Hindi)
**Decision (Prototype):** `speech_to_text` with `onDevice: true`, supporting `en-IN` / `en-US` and `hi-IN`.
**Why:**
- Uses the operating system's built-in on-device speech recognition packs (no 150 MB model bundled inside the prototype APK).
- Clean Dart API that works across Android and iOS.
- On devices without offline language packs (or on desktop web), the user can still type or use a clearly labelled demo sample, and `SpeechService` is abstracted so a bundled model can be plugged in later.

**Upgrade Path (Air-gapped Production):** Swap the implementation behind `lib/services/speech_service.dart` to **`sherpa_onnx`** with INT8-quantized multilingual Whisper or Zipformer models so 100% offline Hindi + English works even on phones without OS language packs.

## 3. LLM & Secure Backend Proxy
**Decision:** **Gemini API** (`gemini-2.5-flash`, configurable via `GEMINI_MODEL`), called strictly through a tiny backend in `backend/`.
**Why:**
- Native structured JSON output (`responseMimeType: "application/json"` + `responseSchema`) reduces broken/malformed replies.
- Strong English, Hindi, and Hinglish understanding.
- The API key lives ONLY in `backend/.env` or Vercel Environment Variables — **never in the Flutter app or GitHub**.
- Two drop-in entry points are provided:
  - `backend/api/extract.js` — Vercel Serverless Function (deploy `backend/` to Vercel in one step).
  - `backend/server.js` — Zero-dependency local Node.js server (`node backend/server.js`).
- If the backend is unreachable or offline, the app:
  1. Saves the transcript and card request into the **local offline queue** (`OfflineQueueService`) so it syncs when connectivity returns.
  2. Still generates a **clearly labelled local fallback card** (`SIMULATED — rule-based offline preview`) so the survivor gets immediate feedback and the demo works even without an API key.

## 4. Rescuer View Location
**Decision:** Inside the **same Flutter app** (bottom navigation with Survivor SOS, Rescuer, and AlertNet tabs).
**Why:**
- Simpler for a beginner team to maintain (one repo, one build, zero duplicated models or triage rules).
- Works on both mobile AND web, so you can open two windows side-by-side to watch incidents sync live.

## 5. Real vs. Simulated Summary

| Feature | Status in Prototype |
| --- | --- |
| Triage colour rules (`triage_rules.dart`) | **REAL** — deterministic code rules, unit-tested. Never decided by AI. |
| Haversine 5 km radius calculation | **REAL** — pure math in `haversine.dart`, unit-tested. |
| OpenStreetMap display (`flutter_map`) | **REAL** — free OSM tiles, no paid API key. |
| GPS location (`geolocator`) | **REAL** — requests device permission; falls back cleanly if denied. |
| On-device STT (`speech_to_text`) | **REAL** on Android/iOS with offline language packs; browser fallback on web. |
| Read-back confirmation (`flutter_tts`) | **REAL** — spoken + visual confirmation before submission. |
| Original voice recording (`record`) | **REAL** — saved locally on device when microphone permission is granted. |
| Offline queue (`shared_preferences`) | **REAL** — persists pending reports and retries when online. |
| Gemini card extraction (`backend/`) | **REAL** when `GEMINI_API_KEY` is set on the backend; **SIMULATED** local rule-based fallback if offline or unconfigured. |
| Firebase Firestore live sync | **REAL** when configured with `--dart-define=USE_FIREBASE=true`; **SIMULATED** local demo sync (`shared_preferences` + stream) by default. |
| AlertNet dispatch & subscribers | **SIMULATED** — fake subscribers, 5 km preview circle, coordinator approval required. No real alerts or SMS are ever sent. |
