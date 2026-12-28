"""Phone notifications: POST /push {"notification_id": "..."}

The app saves a notification in Firestore, where the security rules check it,
and then asks this server to show it on the receiver's phone. The server reads
the text from Firestore, so a caller can never choose the text or the receiver.

Setting (environment variable, never a file in the repository):
    FIREBASE_SERVICE_ACCOUNT   the service account's JSON key

Without it the endpoint answers 503 and the rest of the server works as before.
"""

from __future__ import annotations

import json
import logging
import os
from datetime import datetime, timedelta, timezone
from typing import Callable

from fastapi import APIRouter, Header, HTTPException
from pydantic import BaseModel, Field

log = logging.getLogger("fixmate_push")
MAX_AGE = timedelta(hours=24)
MAX_PHONES = 10
SCOPES = [
    "https://www.googleapis.com/auth/datastore",
    "https://www.googleapis.com/auth/firebase.messaging",
]


class PushIn(BaseModel):
    notification_id: str = Field(pattern=r"^[A-Za-z0-9-]{1,80}$")


class PushOut(BaseModel):
    sent: int


class PushService:
    """[session] sends signed requests; [verify] returns a caller's user ID."""

    def __init__(self, project: str, session, verify: Callable[[str], str]):
        self._session = session
        self.verify = verify
        self._docs = (f"https://firestore.googleapis.com/v1/projects/{project}"
                      "/databases/(default)/documents")
        self._fcm = f"https://fcm.googleapis.com/v1/projects/{project}/messages:send"

    @classmethod
    def from_environment(cls) -> "PushService | None":
        raw = os.environ.get("FIREBASE_SERVICE_ACCOUNT", "").strip()
        if not raw:
            return None
        try:
            from google.auth.transport.requests import AuthorizedSession, Request
            from google.oauth2 import id_token, service_account

            info = json.loads(raw)
            project = info["project_id"]
            credentials = service_account.Credentials.from_service_account_info(info, scopes=SCOPES)
        except Exception as exc:  # noqa: BLE001 - never log the key itself
            log.error("FIREBASE_SERVICE_ACCOUNT is not usable: %s", type(exc).__name__)
            return None
        request = Request()
        return cls(project, AuthorizedSession(credentials), lambda token: id_token.verify_firebase_token(
            token, request, audience=project, clock_skew_in_seconds=10)["sub"])

    def _call(self, method: str, url: str, **kwargs):
        return self._session.request(method, url, timeout=15, **kwargs)

    def send(self, notification_id: str) -> int:
        """Shows the notification on the receiver's phones, at most once."""
        url = f"{self._docs}/notifications/{notification_id}"
        response = self._call("GET", url)
        if response.status_code == 404:
            raise HTTPException(404, "Notification not found.")
        response.raise_for_status()
        doc = response.json()
        fields = doc["fields"]

        def text(name: str) -> str:
            return fields.get(name, {}).get("stringValue", "")

        created = fields.get("createdAt", {}).get("timestampValue")
        too_old = not created or (
            datetime.now(timezone.utc) - datetime.fromisoformat(created.replace("Z", "+00:00")) > MAX_AGE)
        if too_old or "pushedAt" in fields:
            return 0
        # Only one of several simultaneous requests can make this change.
        claim = self._call("PATCH", url, params={
            "updateMask.fieldPaths": "pushedAt",
            "currentDocument.updateTime": doc["updateTime"],
        }, json={"fields": {"pushedAt": {"timestampValue": datetime.now(timezone.utc).isoformat()}}})
        if claim.status_code in (400, 409, 412):
            return 0
        claim.raise_for_status()

        rows = self._call("POST", f"{self._docs}:runQuery", json={"structuredQuery": {
            "from": [{"collectionId": "device_tokens"}],
            "where": {"fieldFilter": {"field": {"fieldPath": "userId"}, "op": "EQUAL",
                                      "value": {"stringValue": text("userId")}}},
            "limit": MAX_PHONES,
        }})
        rows.raise_for_status()
        data = {"notificationId": notification_id, "type": text("type")}
        # These types are about the account, so there is no booking to open.
        if text("type") not in ("accountStatusChanged", "platformNotice"):
            data["bookingId"] = text("relatedEntityId")
        sent = 0
        for row in rows.json():
            name = row.get("document", {}).get("name")
            if not name:
                continue
            answer = self._call("POST", self._fcm, json={"message": {
                "fid": name.rsplit("/", 1)[1],
                "notification": {"title": text("title"), "body": text("body")[:1000]},
                "data": data,
                "android": {"priority": "HIGH", "notification": {
                    "channel_id": "fixmate_updates", "tag": notification_id}},
            }})
            if answer.status_code == 200:
                sent += 1
            elif answer.status_code == 404:  # the app was removed from that phone
                self._call("DELETE", f"https://firestore.googleapis.com/v1/{name}")
            else:
                log.warning("message refused: %s", answer.status_code)
        return sent


def push_router(service: PushService | None) -> APIRouter:
    router = APIRouter()

    @router.post("/push", response_model=PushOut)
    def push(body: PushIn, authorization: str = Header(default="")) -> PushOut:
        if service is None:
            raise HTTPException(503, "Phone notifications are not set up.")
        scheme, _, token = authorization.partition(" ")
        if scheme != "Bearer" or not token:
            raise HTTPException(401, "Sign in first.")
        try:
            service.verify(token)
        except Exception as exc:  # noqa: BLE001 - any doubt means no access
            log.info("caller refused: %s", type(exc).__name__)
            raise HTTPException(401, "Sign in first.") from exc
        try:
            return PushOut(sent=service.send(body.notification_id))
        except HTTPException:
            raise
        except Exception as exc:  # noqa: BLE001
            log.error("push failed: %s", type(exc).__name__)
            raise HTTPException(502, "The notification could not be sent.") from exc

    return router
