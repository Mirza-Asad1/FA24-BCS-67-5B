"""FixMate AI Smart Service Finder API.

Run (from ai_service/):
    .\\.venv\\Scripts\\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000

Endpoints:
    GET  /health      service and model status
    GET  /categories  the four FixMate categories (exact IDs)
    GET  /model-info  model version, training date, real evaluation metrics
    POST /predict     problem text -> category, confidence, probabilities, explanation
    POST /feedback    user correction of a prediction (text kept only with consent)
    POST /push        show a saved notification on the receiver's phone (see push.py)

Privacy: request text is never written to logs. Feedback text is stored only
when consent=true, after masking phone numbers and email addresses.

Hosting settings (environment variables):
    FIXMATE_AI_FEEDBACK=off      store no feedback (hosts without a lasting disk)
    FIXMATE_AI_RATE_LIMIT=120    POST requests per minute for everyone together
"""

from __future__ import annotations

import json
import logging
import os
import re
import threading
import time
from collections import deque
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from .classifier import CATEGORY_LABELS, LABELS, ServiceClassifier
from .push import PushService, push_router
from .schemas import (
    CategoryOut,
    FeedbackIn,
    FeedbackOut,
    HealthOut,
    PredictIn,
    PredictOut,
)

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_MODEL = ROOT / "models" / "service_classifier.joblib"
DEFAULT_FEEDBACK = ROOT / "feedback" / "feedback.jsonl"
CATEGORY_DESCRIPTIONS = {
    "electrician": "Wiring, breakers, fixtures & fault diagnosis",
    "plumber": "Leaks, pipes, taps, geysers & drains",
    "acTechnician": "Cooling service, gas refill, installation & repair",
    "carpenter": "Doors, locks, hinges, cabinets & wood repair",
}

MAX_BODY_BYTES = 8 * 1024

log = logging.getLogger("fixmate_ai")
_EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+")
_PHONE = re.compile(r"\+?\d[\d\s-]{6,}\d")


def mask_pii(text: str) -> str:
    return _PHONE.sub("[phone]", _EMAIL.sub("[email]", text))


def create_app(model_path: str | Path | None = None,
               feedback_path: str | Path | None = None,
               store_feedback: bool | None = None,
               rate_limit: int | None = None,
               push_service: PushService | None = None) -> FastAPI:
    model_path = Path(model_path or os.environ.get("FIXMATE_AI_MODEL_PATH", DEFAULT_MODEL))
    feedback_path = Path(feedback_path or os.environ.get("FIXMATE_AI_FEEDBACK_PATH", DEFAULT_FEEDBACK))
    if store_feedback is None:
        store_feedback = os.environ.get("FIXMATE_AI_FEEDBACK", "on").lower() != "off"
    if rate_limit is None:
        rate_limit = int(os.environ.get("FIXMATE_AI_RATE_LIMIT", "120"))
    push_service = push_service or PushService.from_environment()
    lock = threading.Lock()
    recent: deque[float] = deque()

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        try:
            app.state.classifier = ServiceClassifier.load(model_path)
            log.info("model loaded from %s", model_path)
        except Exception as exc:  # noqa: BLE001 - report degraded instead of crashing
            app.state.classifier = None
            log.error("model could not be loaded from %s: %s", model_path, exc)
        yield

    app = FastAPI(title="FixMate AI Smart Service Finder", version="1.0.0", lifespan=lifespan)

    # One shared limit: behind a hosting proxy the caller's address can be faked,
    # and this way no addresses have to be kept.
    @app.middleware("http")
    async def limits(request: Request, call_next):
        if request.method == "POST":
            size = request.headers.get("content-length", "")
            if not size.isdigit():
                return JSONResponse({"detail": "Content-Length is required."}, status_code=411)
            if int(size) > MAX_BODY_BYTES:
                return JSONResponse({"detail": "The request is too large."}, status_code=413)
            now = time.monotonic()
            while recent and now - recent[0] >= 60:
                recent.popleft()
            if len(recent) >= rate_limit:
                return JSONResponse({"detail": "Too many requests. Try again in a minute."},
                                    status_code=429, headers={"Retry-After": "60"})
            recent.append(now)
        return await call_next(request)

    # Added after the limits, so browsers can read those answers too.
    origins = os.environ.get("FIXMATE_AI_CORS_ORIGINS", "*").split(",")
    app.add_middleware(CORSMiddleware, allow_origins=origins,
                       allow_methods=["GET", "POST"], allow_headers=["Content-Type", "Authorization"])
    app.include_router(push_router(push_service))

    def classifier() -> ServiceClassifier:
        clf = getattr(app.state, "classifier", None)
        if clf is None:
            raise HTTPException(status_code=503, detail="Model is not loaded. Run training/train.py first.")
        return clf

    @app.get("/health", response_model=HealthOut)
    def health() -> HealthOut:
        clf = getattr(app.state, "classifier", None)
        return HealthOut(status="ok" if clf else "degraded", model_loaded=clf is not None,
                         model_version=clf.bundle["model_version"] if clf else None,
                         feedback_stored=store_feedback, push_ready=push_service is not None)

    @app.get("/categories", response_model=list[CategoryOut])
    def categories() -> list[CategoryOut]:
        return [CategoryOut(id=c, label=CATEGORY_LABELS[c], description=CATEGORY_DESCRIPTIONS[c])
                for c in LABELS]

    @app.get("/model-info")
    def model_info() -> dict:
        return classifier().info

    @app.post("/predict", response_model=PredictOut)
    def predict(body: PredictIn) -> dict:
        return classifier().predict(body.text)

    @app.post("/feedback", response_model=FeedbackOut)
    def feedback(body: FeedbackIn) -> FeedbackOut:
        if not store_feedback:
            return FeedbackOut(stored=False, text_stored=False)
        record = {
            "received_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "predicted_category": body.predicted_category,
            "corrected_category": body.corrected_category,
            "confidence": body.confidence,
            "model_version": body.model_version,
            "consent": body.consent,
            "text": mask_pii(body.text) if body.consent and body.text else None,
        }
        feedback_path.parent.mkdir(parents=True, exist_ok=True)
        with lock, feedback_path.open("a", encoding="utf-8") as f:
            f.write(json.dumps(record, ensure_ascii=False) + "\n")
        return FeedbackOut(stored=True, text_stored=body.consent)

    return app


app = create_app()
