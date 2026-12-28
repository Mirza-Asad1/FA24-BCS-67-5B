import json
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.main import create_app, mask_pii

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "models" / "service_classifier.joblib"
CATS = {"electrician", "plumber", "acTechnician", "carpenter"}


@pytest.fixture()
def feedback_file(tmp_path):
    return tmp_path / "feedback.jsonl"


@pytest.fixture()
def client(feedback_file):
    with TestClient(create_app(model_path=MODEL, feedback_path=feedback_file)) as c:
        yield c


@pytest.fixture()
def client_no_model(tmp_path):
    app = create_app(model_path=tmp_path / "missing.joblib", feedback_path=tmp_path / "fb.jsonl")
    with TestClient(app) as c:
        yield c


# ---------- /health ----------
def test_health_ok(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok", "model_loaded": True, "model_version": "1.0.0",
                        "feedback_stored": True, "push_ready": False}


def test_health_degraded_without_model(client_no_model):
    r = client_no_model.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "degraded"
    assert r.json()["model_loaded"] is False


# ---------- /categories ----------
def test_categories_exact_ids(client):
    r = client.get("/categories")
    assert r.status_code == 200
    body = r.json()
    assert [c["id"] for c in body] == ["electrician", "plumber", "acTechnician", "carpenter"]
    assert body[2]["label"] == "AC Technician"


# ---------- /model-info ----------
def test_model_info_matches_metrics_file(client):
    r = client.get("/model-info")
    assert r.status_code == 200
    info = r.json()
    metrics = json.loads((ROOT / "reports" / "metrics.json").read_text(encoding="utf-8"))
    assert info["dataset_type"] == "synthetic"
    assert info["test_metrics"]["macro_f1"] == metrics["model"]["test"]["macro_f1"]
    assert info["challenge_metrics"]["accuracy"] == metrics["model"]["challenge"]["accuracy"]
    assert set(info["labels"]) == CATS


def test_model_info_503_without_model(client_no_model):
    assert client_no_model.get("/model-info").status_code == 503


# ---------- /predict ----------
@pytest.mark.parametrize("text,expected", [
    ("pankha nahi chal raha", "electrician"),
    ("kitchen sink is blocked", "plumber"),
    ("AC is not cooling at all", "acTechnician"),
    ("darwaza band nahi ho raha", "carpenter"),
])
def test_predict_known_examples(client, text, expected):
    r = client.post("/predict", json={"text": text})
    assert r.status_code == 200
    body = r.json()
    assert body["category_id"] == expected
    assert body["low_confidence"] is False
    assert body["explanation"]["top_terms"], "explanation should list at least one term"


def test_predict_response_shape(client):
    body = client.post("/predict", json={"text": "socket is sparking in the kitchen"}).json()
    probs = body["probabilities"]
    assert {p["category_id"] for p in probs} == CATS
    assert abs(sum(p["probability"] for p in probs) - 1.0) < 1e-3
    assert probs == sorted(probs, key=lambda p: -p["probability"])
    assert probs[0]["category_id"] == body["category_id"]
    assert body["confidence"] == probs[0]["probability"]
    assert body["model_version"] == "1.0.0"


def test_predict_unknown_words_flagged_low(client):
    body = client.post("/predict", json={"text": "qwxz zzzq plmk"}).json()
    assert body["low_confidence"] is True


@pytest.mark.parametrize("payload", [{"text": ""}, {"text": "   "}, {"text": "ab"},
                                     {"text": "x" * 501}, {}, {"text": 123}])
def test_predict_rejects_bad_input(client, payload):
    assert client.post("/predict", json=payload).status_code == 422


def test_predict_503_without_model(client_no_model):
    assert client_no_model.post("/predict", json={"text": "fan not working"}).status_code == 503


# ---------- /feedback ----------
def test_feedback_with_consent_stores_masked_text(client, feedback_file):
    r = client.post("/feedback", json={
        "text": "fan broken call me 0300-1234567 or ali@example.com",
        "predicted_category": "plumber", "corrected_category": "electrician",
        "confidence": 0.41, "model_version": "1.0.0", "consent": True})
    assert r.status_code == 200
    assert r.json() == {"stored": True, "text_stored": True}
    rec = json.loads(feedback_file.read_text(encoding="utf-8").strip())
    assert rec["corrected_category"] == "electrician"
    assert "0300" not in rec["text"] and "example.com" not in rec["text"]
    assert "[phone]" in rec["text"] and "[email]" in rec["text"]


def test_feedback_without_consent_drops_text(client, feedback_file):
    r = client.post("/feedback", json={
        "text": "door lock is broken", "predicted_category": "electrician",
        "corrected_category": "carpenter"})
    assert r.json() == {"stored": True, "text_stored": False}
    rec = json.loads(feedback_file.read_text(encoding="utf-8").strip())
    assert rec["text"] is None and rec["consent"] is False


def test_feedback_without_text_is_accepted(client, feedback_file):
    r = client.post("/feedback", json={"predicted_category": "plumber",
                                       "corrected_category": "carpenter", "confidence": 0.4})
    assert r.json() == {"stored": True, "text_stored": False}
    assert json.loads(feedback_file.read_text(encoding="utf-8").strip())["text"] is None


@pytest.mark.parametrize("payload", [
    {"predicted_category": "plumber", "corrected_category": "carpenter", "consent": True},
    {"text": "door broken", "predicted_category": "painter", "corrected_category": "carpenter"},
    {"text": "door broken", "predicted_category": "plumber"},
    {"text": "", "predicted_category": "plumber", "corrected_category": "carpenter"},
    {"text": "door broken", "predicted_category": "plumber", "corrected_category": "carpenter", "confidence": 2},
])
def test_feedback_rejects_bad_input(client, payload):
    assert client.post("/feedback", json=payload).status_code == 422


def test_feedback_works_without_model(client_no_model):
    r = client_no_model.post("/feedback", json={
        "text": "tap leaking", "predicted_category": "electrician", "corrected_category": "plumber"})
    assert r.status_code == 200


def test_cors_allows_flutter_web(client):
    r = client.options("/predict", headers={"Origin": "http://localhost:5555",
                                            "Access-Control-Request-Method": "POST",
                                            "Access-Control-Request-Headers": "Content-Type"})
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] in ("*", "http://localhost:5555")


def test_mask_pii():
    assert mask_pii("call +92 300 1234567") == "call [phone]"
    assert "[email]" in mask_pii("mail a.b@c.pk")


# ---------- hosting settings ----------
def test_feedback_can_be_switched_off(feedback_file):
    app = create_app(model_path=MODEL, feedback_path=feedback_file, store_feedback=False)
    with TestClient(app) as c:
        assert c.get("/health").json()["feedback_stored"] is False
        r = c.post("/feedback", json={"text": "door lock is broken", "consent": True,
                                      "predicted_category": "plumber", "corrected_category": "carpenter"})
    assert r.json() == {"stored": False, "text_stored": False}
    assert not feedback_file.exists()


def test_rate_limit_leaves_health_reachable():
    with TestClient(create_app(model_path=MODEL, rate_limit=2)) as c:
        codes = [c.post("/predict", json={"text": "fan not working"}).status_code for _ in range(3)]
        assert codes == [200, 200, 429]
        assert c.get("/health").status_code == 200


def test_large_or_unsized_bodies_are_refused(client):
    assert client.post("/predict", json={"text": "a" * 9000}).status_code == 413
    unsized = client.post("/predict", content=iter([b'{"text": "fan"}']),
                          headers={"Content-Type": "application/json"})
    assert unsized.status_code == 411


def test_browsers_can_read_a_refusal():
    with TestClient(create_app(model_path=MODEL, rate_limit=0)) as c:
        r = c.post("/predict", json={"text": "fan"}, headers={"Origin": "http://localhost:5000"})
    assert r.status_code == 429
    assert r.headers["access-control-allow-origin"] == "*"
