# VoiceRescue & AlertNet (Prototype)

**Doomsday A.I Power Innovations Challenge (December 2026)**

> **Emergency Notice:** VoiceRescue is a **hackathon prototype**. For real emergencies in India, **call 112**.

- **Live Web App:** https://voicerescue-demo.web.app
- **Pitch Deck (PDF):** [docs/Mapping_Every_Call_for_Help.pdf](docs/Mapping_Every_Call_for_Help.pdf)
- **2-Minute Demo Script:** [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md)

Survivors tap **SOS**, describe the emergency by **voice or text** (English or Hindi), hear a **read-back confirmation**, and send a structured **rescue card** to coordinators. **Every colour classification is computed by fixed code rules (never AI opinion)**, and every report awaits **human review**.

---

## Tech Stack

- **App:** Flutter (Android, iOS, Web) — see [docs/DECISIONS.md](docs/DECISIONS.md) for why Flutter was chosen
- **Offline STT:** `speech_to_text` (`onDevice: true`, `en-IN` / `hi-IN`; upgrade path: `sherpa_onnx`)
- **Spoken Read-Back:** `flutter_tts`
- **Local Audio Recording:** `record` (saved on device so coordinators can hear the original message)
- **AI Backend Proxy:** Gemini API via `backend/server.js` (local) or `backend/api/extract.js` (Vercel) — **API key is never inside the app or repo**
- **Database / Sync:** Firebase Firestore (ready via `--dart-define=USE_FIREBASE=true`) with automatic **Local Demo Sync** fallback so the prototype runs out of the box
- **GPS & Map:** `geolocator` + OpenStreetMap (`flutter_map`, no paid API key)
- **AlertNet:** **SIMULATED** — real Haversine 5 km distance filter, fake opted-in subscribers, privacy guard against survivor details, and required coordinator approval

---

## Quick Start (Beginner-Friendly)

### 1. Run the Flutter App (works immediately with Local Demo Sync)
```bash
flutter pub get
flutter run -d chrome   # or run on an Android/iOS device
```

### 2. Optional: Enable Real Gemini AI Extraction
```bash
cd backend
cp .env.example .env
# Edit backend/.env and paste your GEMINI_API_KEY (never commit .env!)
node server.js
```
Then run Flutter pointing at your local backend:
```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000
```
On an Android emulator, use `http://10.0.2.2:3000`.

To deploy the backend to Vercel:
1. Deploy the `backend/` directory to Vercel.
2. Add `GEMINI_API_KEY` (and optionally `GEMINI_MODEL`) in Vercel **Environment Variables**.
3. Pass `--dart-define=API_BASE_URL=https://your-project.vercel.app` when building Flutter.

### 3. Optional: Enable Live Firebase Firestore Sync
1. Create a Firebase project and enable Cloud Firestore.
2. Run `flutterfire configure` (generates `lib/firebase_options.dart`, which is gitignored).
3. Uncomment the `firebase_options.dart` import inside `lib/services/incident_repository.dart`.
4. Run with `--dart-define=USE_FIREBASE=true`.

---

## Project Structure

```text
lib/
  main.dart                         # App entry point, navigation shell & status banner
  models/
    incident.dart                   # RescueCard, PersonTriage, IncidentReport, AlertSubscriber
  services/
    triage_rules.dart               # FIXED rule engine for green/orange/red/grey + 1-5 urgency score
    haversine.dart                  # Real Haversine distance (km) for 5 km AlertNet filter
    place_matcher.dart              # Named-place lookup & GPS disagreement detector
    extraction_service.dart         # Calls backend Gemini proxy + safe "unknown" parser + offline fallback
    speech_service.dart             # On-device English/Hindi STT (speech_to_text) + TTS read-back
    audio_service.dart              # Local voice recording saved on device
    location_service.dart           # GPS helper with permission handling
    incident_repository.dart        # Firestore + Local Demo Sync abstraction
    offline_queue_service.dart      # Saves pending requests locally & syncs when online
    alertnet_service.dart           # SIMULATED AlertNet subscriber list, privacy check & approval
  screens/
    survivor_screen.dart            # SOS button, voice/text input, read-back, card preview, offline queue
    rescuer_screen.dart             # Live incident list, triage filter, OSM map, disagreement warnings, human review
    alertnet_screen.dart            # SIMULATED 5 km radius map, fake subscribers, privacy guard, coordinator approval
  widgets/
    rescue_card_view.dart           # Reusable colour-coded rescue card & person chips
    triage_badge.dart               # Green / Orange / Red / Grey badges & 1-5 urgency pill
backend/
  api/extract.js                    # Vercel Serverless Function for Gemini structured extraction
  server.js                         # Zero-dependency local Node.js proxy server
  .env.example                      # Safe env template (no real keys!)
docs/
  DECISIONS.md                      # Answers to open questions & Real vs. Simulated table
test/
  triage_rules_test.dart            # Unit tests for fixed colour rules & urgency scoring
  haversine_test.dart               # Unit tests for 5 km radius & GPS/place disagreement
  extraction_parser_test.dart       # Unit tests for broken/incomplete AI JSON -> "unknown"
```

---

## Run Tests

```bash
flutter test
flutter analyze
```

---

## Safety & Prototype Rules

1. **No secrets in code or GitHub.** `.env`, `google-services.json`, `GoogleService-Info.plist`, and `lib/firebase_options.dart` are all gitignored.
2. **Never guess.** The AI prompt and JSON parser both force `"unknown"` instead of inventing facts.
3. **Rules decide colour.** AI suggests details and an urgency reason; `triage_rules.dart` decides green/orange/red/grey in code. Missing condition is forced to **grey**.
4. **Human in the loop.** Every incident starts unverified until a rescuer explicitly marks it reviewed.
5. **Privacy in AlertNet.** Only opted-in subscribers are included, and a privacy check blocks messages that appear to contain survivor details.
6. **Real emergencies:** Always direct users to **112**.
