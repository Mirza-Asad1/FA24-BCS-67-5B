# FixMate AI server

FastAPI service that suggests a FixMate category (electrician, plumber, AC technician, carpenter) for a problem described in English or Roman Urdu. The model is TF-IDF + Logistic Regression, trained on synthetic data.

- `GET /health`, `GET /categories`, `GET /model-info`, `POST /predict`, `POST /feedback`
- Requests are limited in size and to 120 per minute in total. Descriptions are never logged or stored.
- This folder is generated from the FixMate project by `ai_service/export_server.py`. Change the project, not this copy.

Deploy on Vercel: import this repository as a new project with the FastAPI preset. The AI Finder needs no environment variables. Phone notifications need `FIREBASE_SERVICE_ACCOUNT` (the JSON key, only in Vercel's settings, never in this repository). `GET /health` shows whether it works.
