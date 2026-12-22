# VoiceRescue & AlertNet — 2-Minute Hackathon Demo Script

> **Important:** Always mention that VoiceRescue is a **prototype**, and for real emergencies in India, **call 112**.

## Before You Start (30 seconds)
1. Ensure the local Gemini backend is running (`node backend/server.js` on `http://localhost:3000`).
2. Open **VoiceRescue** at `http://127.0.0.1:8080` in Google Chrome (press **F5** to refresh).
3. Allow **Microphone** permission if you plan to demo live voice input.

---

## 0:00 – 0:25 · Survivor SOS Terminal
- Show the **Black & Emergency-Red Command Center** UI, the **PROTOTYPE** badge, and the **112 warning banner**.
- Tap **`Sample: EN Red`** (or speak into the **TAP SOS** button to show the animated red waveform).
- Point out:
  - English (`en-IN`) and Hindi (`hi-IN`) language switching.
  - **No-signal test ON** toggle (Offline Queue fallback).
- Tap **`Create Rescue Card`**.

## 0:25 – 0:55 · AI Extraction + Fixed Safety Rules
- Show the **Read-Back Confirmation** box (tap the speaker icon to hear it read back aloud).
- Point out the **`LIVE GEMINI AI`** badge (or **`SIMULATED / OFFLINE AI`** if Google is busy / offline — proving graceful fallback).
- Emphasize the core safety rule: **AI extracts facts, but `triage_rules.dart` (fixed code rules) decides Red / Orange / Grey / Green.** Missing info is always forced **Grey**, never guessed Green.
- Tap **`Fix Details`**, show **per-person status editing** (dropdown + condition note), and tap **`Save`**.
- Tap **`Send Card to Rescuers`**.

## 0:55 – 1:15 · Hindi Support
- Switch to **`Sample: HI Orange`**, tap **`Create Rescue Card`** — show it extracts **`Kothrud Depot`**, **`2` people**, and **ORANGE** (fixed Hindi rules + expanded 28 Indian landmarks + optional Nominatim geocoder).

## 1:15 – 1:40 · Rescuer Command View
- Switch to the **`Rescuer`** tab at the bottom.
- Show:
  - Interactive **OpenStreetMap** with colour-coded triage pins and purple warning triangle for GPS-vs-named-place mismatches.
  - Filter chips (**All**, **Red**, **Orange**, **Grey**, **Green**, **Unverified only**, **Show demo samples (3)**).
  - **Play / Stop** button on any report that has a recorded voice message.
  - Tap **`Mark Human-Reviewed`** — every report requires human sign-off.

## 1:40 – 2:00 · AlertNet (SIMULATED)
- Switch to the **`AlertNet (Sim)`** tab.
- **Explicitly state:** *"AlertNet is clearly labelled SIMULATED — no real SMS or push notifications are sent, and all subscribers are fake demo entries."*
- Pick an alert centre (**Shivajinagar** / **Pune Centre** / **Kothrud**) to show the **real Haversine 5 km circle** updating live.
- Try typing a phone number in the message box to show the **Privacy Guard** blocking survivor details.
- Remove the phone number, check the **coordinator confirmation checkbox**, and tap **`Simulate Alert`**.
