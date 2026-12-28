# FixMate AI Smart Service Finder: Project Documentation

## 1. Summary

Customers often know the problem ("AC se pani tapak raha hai", "switch board is sparking") but not which tradesperson to call. The **AI Smart Service Finder** lets a customer describe the problem in English or Roman Urdu. Then it:

1. **predicts the service category** with a trained machine-learning classifier (TF-IDF + Logistic Regression), shows its confidence, all four probabilities and the words that drove the prediction;
2. lets the customer **confirm or correct** the category, and records corrections as feedback (the description is included only with consent);
3. **ranks available providers** in the chosen category with a **transparent rule-based score** (not ML), showing each provider's point breakdown;
4. hands off to the **existing booking flow** with the description pre-filled.

It is added to the existing Customer dashboard without redesigning other screens.

## 2. Architecture

```
Flutter app (lib/)                                Python AI service (ai_service/)
-------------------------------------------      ----------------------------------------
Customer Home  -- "AI Smart Service Finder" card
      |
/customer/ai-finder  (AiServiceFinderScreen)
      | text                    POST /predict ->  FastAPI app.main  -> ServiceClassifier
      |                      <- category, confidence,     (loads models/service_classifier.joblib)
      |                         probabilities, top terms
      | correction             POST /feedback ->  feedback/feedback.jsonl (consented text only)
      v
ProviderRanking (Dart, rules)  <- providers, users, categories from FixMateStoreNotifier
      v
/customer/book/:id?desc=...  (existing BookingRequestScreen, unchanged)
```

**The two AI-related parts are deliberately separate:**

| | Category classifier | Provider ranking |
|---|---|---|
| Kind | Machine learning (trained) | Fixed rules (no learning) |
| Where | Python, `ai_service/` | Dart, `lib/domain/services/provider_ranking.dart` |
| Input | Problem text | Provider profiles from the app store, customer's area |
| Output | Category, probabilities, explanation | Ordered providers, 0-100 score with per-factor points |
| Evaluated by | `AI_MODEL_EVALUATION.md` | Unit tests in `test/provider_ranking_test.dart` |

The ranking runs in Dart because provider data lives in the app's local store (`FixMateStoreNotifier`). When that data moves to a backend, the same rules can move with it.

## 3. Files

**New**

| File | Purpose |
|---|---|
| `ai_service/data/generate_dataset.py` | Seeded synthetic dataset generator |
| `ai_service/data/fixmate_service_requests.csv` | Synthetic dataset (1,200 rows) |
| `ai_service/data/challenge_set.csv` | Hand-written challenge set (60 rows) |
| `ai_service/data/splits/` | Saved 70/15/15 split |
| `ai_service/training/train.py` | Split, baselines, model selection, evaluation, saves model and reports |
| `ai_service/app/classifier.py` | Loads the model, predicts and explains |
| `ai_service/app/schemas.py` | Request/response models and validation |
| `ai_service/app/main.py` | FastAPI app (`create_app` factory) |
| `ai_service/models/service_classifier.joblib` | Trained model bundle |
| `ai_service/reports/` | `metrics.json`, `evaluation_summary.md`, confusion-matrix PNGs |
| `ai_service/tests/` | `test_api.py`, `test_model.py` (34 tests) |
| `ai_service/requirements.txt`, `pytest.ini` | Pinned dependencies, test config |
| `lib/data/ai/ai_service_client.dart` | HTTP client, response models, `aiServiceClientProvider` |
| `lib/domain/services/provider_ranking.dart` | Rule-based provider ranking |
| `lib/features/customer/presentation/screens/ai_service_finder_screen.dart` | The finder screen |
| `test/provider_ranking_test.dart` | 8 ranking unit tests |
| `test/ai_service_finder_test.dart` | 6 widget tests with a fake AI client |
| `test/ai_service_client_live_test.dart` | Contract tests against a running API (skipped unless `AI_LIVE_URL` is set) |
| `CLAUDE.md`, `AI_PROJECT_DOCUMENTATION.md`, `AI_MODEL_EVALUATION.md` | Documentation |

**Modified**

| File | Change |
|---|---|
| `lib/main.dart` | One route: `/customer/ai-finder` (customer-only through the existing role guard) |
| `lib/features/customer/presentation/screens/customer_home_screen.dart` | One entry card under the search bar |
| `pubspec.yaml` / `pubspec.lock` | `http: ^1.7.0` as a direct dependency (already resolved as 1.7.0 transitively) |
| `android/app/src/debug/AndroidManifest.xml` | `usesCleartextTraffic="true"` for **debug builds only**, to reach the local API over HTTP |
| `.gitignore` | Ignores `ai_service/.venv/`, caches and `ai_service/feedback/` |
| `README.md`, `FIXMATE_PROJECT_STATUS.md` | Documentation |

Not changed: booking screen, store, entities, business rules, provider and admin features, theme.

## 4. API reference (FastAPI, `ai_service/app/main.py`)

| Method | Path | Success | Errors |
|---|---|---|---|
| GET | `/health` | `{"status":"ok","model_loaded":true,"model_version":"1.0.0"}` (or `"degraded"` when the model is missing) | none |
| GET | `/categories` | The four categories: `id`, `label`, `description` | none |
| GET | `/model-info` | Version, training time, algorithm, features, C, `dataset_type: "synthetic"`, threshold, test and challenge metrics | 503 if the model is not loaded |
| POST | `/predict` | `{"text": "..."}` → `category_id`, `category_label`, `confidence`, `low_confidence`, `probabilities[]` (sorted), `explanation{top_terms[], word_evidence_share, known_word_features, method}`, `model_version` | 422 for empty, under 3 or over 500 characters, or a non-string; 503 if the model is not loaded |
| POST | `/feedback` | `{"predicted_category","corrected_category","confidence"?,"model_version"?,"consent","text"?}` → `{"stored":true,"text_stored":bool}` | 422 for an unknown category, confidence outside 0-1, or `consent:true` without text |

Interactive docs are served at `http://localhost:8000/docs` while the API is running.

Configuration (environment variables): `FIXMATE_AI_MODEL_PATH`, `FIXMATE_AI_FEEDBACK_PATH`, `FIXMATE_AI_CORS_ORIGINS` (default `*`, which is acceptable for local development only).

## 5. Flutter integration

- **Entry:** Customer Home shows an "AI Smart Service Finder" card under the search bar, built from the existing `FixMateCard` and theme tokens. Nothing else on Home changed.
- **Screen:** `AiServiceFinderScreen` uses only existing widgets (`FixMateAppBar`, `FixMateTextField`, `FixMateButton`, `FixMateFilterChip`, `FixMateCard`, `FixMateStatusBadge`, `FixMateDisclaimerBanner`, `FixMateEmptyState`, `FixMateAmbientBackdrop`, `FixMateResponsiveContainer`).
- **States:**
  - *Confident prediction:* the category is pre-selected and ranked providers appear immediately.
  - *Low confidence:* a "Not sure (NN%)" badge, "Please confirm the right service", and **no providers until the user chooses**.
  - *Correction:* tapping another category re-ranks immediately and sends feedback once. The predicted label is struck through and "You changed this to …" is shown.
  - *API unreachable or model not loaded:* a clear error banner. The user can still choose a category by hand and continue. No fake prediction is ever shown.
  - *Category paused by Admin:* a banner, and no booking.
- **Booking hand-off:** "Request Booking" pushes `/customer/book/<providerId>?desc=<description>`, the existing route and screen.
- **State management:** a Riverpod `Provider<AiServiceClient>` (`aiServiceClientProvider`), overridden with a fake in tests. Provider data comes from the existing `fixMateStoreProvider`.
- **API address:** `--dart-define=AI_API_BASE_URL=...`. Defaults: `http://10.0.2.2:8000` on the Android emulator, `http://localhost:8000` on web, desktop and the iOS simulator. On a physical phone, use the PC's LAN IP and start the API with `--host 0.0.0.0`.

## 6. Provider ranking rules

Hard filters (a provider is not listed if any fails):
- same category as chosen;
- category not paused by Admin;
- provider account active, with a verified email (`BookingRules.canProviderReceiveRequests`, the same rule the booking flow uses).

Score out of 100:

| Factor | Max | Rule |
|---|---|---|
| Availability | 25 | 25 if online now, else 0 |
| Service area | 25 | 25 if the customer's default address area is one of the provider's service areas; 15 if within the provider's service radius; else 0 |
| Rating | 30 | rating / 5 × 30. **If the provider has no reviews, a neutral 15**: an unreviewed rating is not evidence, so it neither helps nor hurts |
| Experience | 20 | min(years, 10) / 10 × 20 |

Ties are broken by shorter distance, then name. Every card shows each factor's points and the reason. Price is deliberately **not** in the score: it is shown on the card and left to the customer.

## 7. Testing

| Suite | Command | Result (2026-12-21) |
|---|---|---|
| Backend | `cd ai_service; .\.venv\Scripts\python.exe -m pytest -q` | 34 passed |
| Flutter | `flutter test` | All pass (23 existing + 15 new; 3 live-contract tests skipped without `AI_LIVE_URL`) |
| Flutter analyzer | `flutter analyze` | 1 info (pre-existing, `lib/shared/ui_helpers.dart:82`) |
| Live contract | API running, then `flutter test test/ai_service_client_live_test.dart --dart-define=AI_LIVE_URL=http://127.0.0.1:8000` | 4 passed |
| Manual, web build in a browser at 430×900 | Customer App → AI card → "AC se pani tapak raha hai bedroom mein" → AC Technician 97% → correct to Plumber → ranked plumbers → Request Booking | Worked; the booking screen opened with the description pre-filled; feedback stored with `text: null` (no consent) |

Screenshots (retaken on 2026-12-27 with the new UI) are in `docs/screenshots/` (Home card, explained prediction, rule-based ranking, low-confidence confirmation).

Backend tests cover every endpoint: success, validation errors, the model-missing case (503 and degraded health), consent and no-consent storage, phone/email masking, and CORS. Model tests check that the labels match the Dart enum, the dataset is labelled synthetic and balanced, the challenge set doesn't overlap, the split is correct, and the saved metrics are internally consistent and beat both baselines.

## 8. Ethics

### Privacy
- The API never logs request text. Uvicorn's access log shows only method, path and status.
- Feedback stores the description **only when the customer ticks the consent box**. Without consent, the app does not even send it; only the predicted and corrected categories are stored.
- Phone numbers and email addresses in consented text are masked (`[phone]`, `[email]`) before storage.
- No name, user ID, address or location is sent to the AI service. Provider ranking runs on the device using data the app already holds.
- Feedback is a local JSON-lines file (`ai_service/feedback/`), ignored by git. A real deployment needs a retention period, access control and a way for users to request deletion.

### Bias and fairness
- The training data is synthetic and written by one author, so it reflects that author's phrasing. Urban Lahore/Pakistani English and Roman Urdu are covered; Urdu script, Punjabi, Sindhi, Pashto and regional spellings are not. Customers who write in these will get worse predictions, as the "pankhay" error shows. The app's manual choice and correction are always available, so nobody is blocked.
- Ranking fairness: new providers with no reviews get neutral rating points rather than zero (unfairly harsh) or full credit for an unreviewed rating (unfair to providers with real reviews). Experience is capped at 10 years, so long careers don't dominate. Price is excluded from the score to avoid pushing toward cheaper work by default.
- Offline providers are still listed (with 0 availability points) rather than hidden, so the customer sees the full picture.

### Consent
- Using the finder is optional: the normal category tiles, search and Discover screen are unchanged.
- Sharing a description is opt-in, default off, and explained next to the checkbox.

### Human oversight
- The AI only *suggests*. The customer confirms the category and chooses the provider; the provider still accepts or rejects the request through the existing flow.
- Low-confidence predictions are never applied automatically.
- Every prediction is labelled as AI, shows its confidence and reasons, and says it "can be wrong".
- The screen does not replace the app's existing emergency-safety notice. FixMate is not an emergency service.
- Corrections are not used to retrain automatically. A person should review feedback before any is added to training data.

## 9. Known limitations and what was out of scope for one day

- Real-world accuracy is unknown, because there is no real labelled data (see `AI_MODEL_EVALUATION.md`).
- The model cannot reject out-of-scope requests (for example a broken phone).
- The API is online on a free Vercel plan (https://fixmate-ai-server.vercel.app) since 2026-12-27. Prediction needs no sign-in; POST requests are limited to 120 per minute per running instance and 8 KB. The free plan is for personal, non-commercial use.
- Online, feedback is switched off because the free server keeps no files, and the app hides the consent box there. The feedback parts of this document describe a server run on your own computer.
- The same server can also deliver phone notifications (`POST /push`, code ready on 2026-12-27, not online yet). That is separate from the AI model: it needs the user's sign-in token and reads the message from the database, so a caller cannot choose the text or the receiver.
- Release Android builds would need HTTPS (cleartext is enabled for debug only) and the `INTERNET` permission in the main manifest.
- Not tested on a physical phone or emulator in this session. Tested with widget tests and a Flutter web build in a browser.
- There is no Admin view of AI feedback and no retraining pipeline.
- The ranking uses the customer's default saved address, not the address chosen on Home.
