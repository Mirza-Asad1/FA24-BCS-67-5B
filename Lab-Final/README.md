# FixMate

FixMate is a Flutter app for booking home-repair professionals in Pakistan (Electrician, Plumber, AC Technician, Carpenter). It has a Customer and Provider mobile app (`lib/main.dart`) and a separate Admin web console (`lib/main_admin.dart`). It runs in two modes: online (Firebase sign-in and Firestore, with the AI service hosted at https://fixmate-ai-server.vercel.app) or offline with local demo data. See `FIXMATE_PROJECT_STATUS.md` for what is and isn't production-ready.

It includes the **AI Smart Service Finder**: a customer describes a problem in English or Roman Urdu, a trained classifier suggests the right service (with confidence and reasons), the customer confirms or corrects it, and providers are ranked by transparent rules before the normal booking flow. Details: `AI_PROJECT_DOCUMENTATION.md` (design, API, ethics) and `AI_MODEL_EVALUATION.md` (dataset and real metrics).

## Requirements

- Flutter 3.47.2 / Dart 3.13.2
- Python 3.12 (for the AI service)

## Quick start (online mode)

The AI service and the database are already online, so only Flutter is needed:

```powershell
flutter pub get
flutter run -d chrome --web-port 5000 --dart-define-from-file=config/firebase_online.json
```

`config/firebase_online.json` holds only Firebase's public app options, not secrets. Access is controlled by `firebase/firestore.rules`. Google sign-in on Android works only in builds signed with a key registered in the Firebase project.

The sections below run everything locally instead.

## 1. Start the AI service

```powershell
cd ai_service
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Check that it's running at `http://localhost:8000/health`. The interactive API docs are at `http://localhost:8000/docs`. The trained model is included in `ai_service/models/`. To rebuild the dataset and retrain:

```powershell
.\.venv\Scripts\python.exe data\generate_dataset.py
.\.venv\Scripts\python.exe training\train.py
```

## 2. Run the app with local demo data

```powershell
flutter pub get
flutter run
```

- **Android emulator:** works with the defaults (`http://10.0.2.2:8000`).
- **Web / Windows / iOS simulator:** works with the defaults (`http://localhost:8000`).
- **Physical phone (same Wi-Fi as the PC):** `flutter run --dart-define=AI_API_BASE_URL=http://<PC-LAN-IP>:8000`

In the app: **Customer App → "AI Smart Service Finder" card → describe the problem → Find the Right Service**. If the AI service isn't running, the screen says so and you can still pick a service by hand.

Admin console with demo data: `flutter run -d chrome -t lib/main_admin.dart`

Admin console with the online data (needs an account listed in the `admins` collection): `flutter run -d chrome --web-port 5001 -t lib/main_admin.dart --dart-define-from-file=config/firebase_online.json`

## 3. Tests

```powershell
flutter test
flutter analyze
cd ai_service; .\.venv\Scripts\python.exe -m pytest -q
```

Optional contract test of the real HTTP client against the running API:

```powershell
flutter test test/ai_service_client_live_test.dart --dart-define=AI_LIVE_URL=http://127.0.0.1:8000
```

## Project layout

```
lib/
  core/        theme, widgets, constants (service categories), config
  domain/      entities, enums, business rules, provider_ranking.dart
  data/        demo store (Riverpod), firebase bootstrap, ai/ai_service_client.dart
  features/    auth, customer (incl. ai_service_finder_screen.dart), provider, admin
ai_service/
  data/        synthetic dataset, generator, hand-written challenge set, splits
  training/    train.py (baselines, model selection, evaluation)
  app/         FastAPI app, classifier + explanations, schemas
  models/      trained model bundle
  reports/     metrics.json, evaluation summary, confusion matrices
  tests/       pytest suites
firebase/
  firestore.rules        security rules for the online database
  tests/                 rules tests against the local emulators
  demo_accounts.py, demo_bookings.py   demo data for the online app
config/        public Firebase options for online mode
```

Notes for contributors and AI assistants are in `CLAUDE.md`.
