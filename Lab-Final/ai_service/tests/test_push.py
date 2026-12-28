"""/push against a small stand-in for Firestore and Firebase Cloud Messaging."""

from datetime import datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.push import PushService

ID = "notif-1"
AUTH = {"Authorization": "Bearer good"}


class Answer:
    def __init__(self, status=200, body=None):
        self.status_code, self._body = status, body

    def json(self):
        return self._body

    def raise_for_status(self):
        if self.status_code >= 400:
            raise RuntimeError(self.status_code)


class FakeGoogle:
    """Keeps one notification and the phones of its receiver."""

    def __init__(self):
        self.sent, self.deleted, self.version = [], [], 1
        self.phones, self.gone, self.fail = ["phone-a"], set(), False
        self.lost_race = False
        self.fields = {
            "userId": {"stringValue": "u1"}, "type": {"stringValue": "bookingRequest"},
            "title": {"stringValue": "New request"}, "body": {"stringValue": "Sana needs a plumber."},
            "relatedEntityId": {"stringValue": "b1"},
            "createdAt": {"timestampValue": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")},
        }

    def request(self, method, url, timeout, params=None, json=None):
        if self.fail:
            return Answer(500)
        if url.endswith("messages:send"):
            if json["message"]["fid"] in self.gone:
                return Answer(404)
            self.sent.append(json["message"])
            return Answer()
        if url.endswith(":runQuery"):
            assert json["structuredQuery"]["where"]["fieldFilter"]["value"] == self.fields["userId"]
            return Answer(body=[{"document": {"name": f"projects/p/databases/(default)/documents/device_tokens/{p}"}}
                                for p in self.phones] or [{"readTime": "now"}])
        if method == "DELETE":
            self.deleted.append(url)
            return Answer()
        if not url.endswith(f"/notifications/{ID}"):
            return Answer(404)
        if method == "PATCH":
            if self.lost_race or params["currentDocument.updateTime"] != f"v{self.version}":
                return Answer(400)
            self.fields.update(json["fields"])
            self.version += 1
            return Answer()
        return Answer(body={"fields": dict(self.fields), "updateTime": f"v{self.version}"})


@pytest.fixture()
def google():
    return FakeGoogle()


@pytest.fixture()
def client(google, tmp_path):
    def verify(token):
        if token != "good":
            raise ValueError("bad token")
        return "caller"
    service = PushService("p", google, verify)
    with TestClient(create_app(model_path=tmp_path / "none", push_service=service)) as c:
        yield c


def push(client, headers=AUTH, notification_id=ID):
    return client.post("/push", json={"notification_id": notification_id}, headers=headers)


def test_sends_the_saved_text_to_the_receiver(client, google):
    r = push(client)
    assert (r.status_code, r.json()) == (200, {"sent": 1})
    message = google.sent[0]
    assert message["fid"] == "phone-a"
    assert message["notification"] == {"title": "New request", "body": "Sana needs a plumber."}
    assert message["data"]["bookingId"] == "b1"
    assert message["android"]["priority"] == "HIGH"


def test_is_sent_only_once(client, google):
    assert push(client).json() == {"sent": 1}
    assert push(client).json() == {"sent": 0}
    assert len(google.sent) == 1


def test_simultaneous_request_does_not_send_twice(client, google):
    google.lost_race = True
    assert push(client).json() == {"sent": 0}
    assert google.sent == []


@pytest.mark.parametrize("headers", [{}, {"Authorization": "Bearer bad"}, {"Authorization": "good"}])
def test_needs_a_signed_in_user(client, google, headers):
    assert push(client, headers).status_code == 401
    assert google.sent == []


def test_unknown_notification(client):
    assert push(client, notification_id="other").status_code == 404


@pytest.mark.parametrize("bad", ["", "../users/u1", "a" * 81])
def test_bad_ids_are_refused(client, bad):
    assert push(client, notification_id=bad).status_code == 422


def test_old_notifications_stay_quiet(client, google):
    old = datetime.now(timezone.utc) - timedelta(hours=25)
    google.fields["createdAt"] = {"timestampValue": old.isoformat().replace("+00:00", "Z")}
    assert push(client).json() == {"sent": 0}


def test_every_phone_gets_it_and_removed_apps_are_forgotten(client, google):
    google.phones, google.gone = ["phone-a", "phone-b", "phone-c"], {"phone-b"}
    assert push(client).json() == {"sent": 2}
    assert [url.rsplit("/", 1)[1] for url in google.deleted] == ["phone-b"]


def test_no_phone_registered(client, google):
    google.phones = []
    assert push(client).json() == {"sent": 0}


def test_account_messages_open_no_booking(client, google):
    google.fields["type"] = {"stringValue": "accountStatusChanged"}
    push(client)
    assert "bookingId" not in google.sent[0]["data"]


def test_google_problem_gives_a_clear_error(client, google):
    google.fail = True
    assert push(client).status_code == 502


def test_not_set_up(tmp_path, monkeypatch):
    monkeypatch.delenv("FIREBASE_SERVICE_ACCOUNT", raising=False)
    with TestClient(create_app(model_path=tmp_path / "none")) as c:
        assert push(c).status_code == 503
        assert c.get("/health").json()["push_ready"] is False


def test_damaged_key_is_not_used_or_logged(tmp_path, monkeypatch, caplog):
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT", '{"private_key": "very-secret"')
    with TestClient(create_app(model_path=tmp_path / "none")) as c:
        assert push(c).status_code == 503
    assert "very-secret" not in caplog.text
