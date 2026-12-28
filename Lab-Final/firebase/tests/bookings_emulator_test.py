"""Booking security-rules checks against the LOCAL Firebase emulators.

Start the emulators first (see accounts_emulator_test.py), then run:
  python tests/bookings_emulator_test.py
"""

import sys
import uuid
from datetime import datetime, timedelta, timezone

import accounts_emulator_test as base
from accounts_emulator_test import DOCS, PROJECT, call, check, read, register, sign_up, verify_email

ROOT = f"projects/{PROJECT}/databases/(default)/documents"


def now(**delta):
    return (datetime.now(timezone.utc) + timedelta(**delta)).replace(microsecond=0)


def encode(value):
    if isinstance(value, datetime):
        return {"timestampValue": value.isoformat().replace("+00:00", "Z")}
    if isinstance(value, float):
        return {"doubleValue": value}
    if isinstance(value, list):
        return {"arrayValue": {"values": [encode(v) for v in value]}}
    if isinstance(value, dict):
        return {"mapValue": {"fields": {k: encode(v) for k, v in value.items()}}}
    return base.encode(value)


def put(path, data):
    return {"update": {"name": f"{ROOT}/{path}", "fields": {k: encode(v) for k, v in data.items()}}}


def patch(path, data):
    return {**put(path, data), "updateMask": {"fieldPaths": list(data)}, "currentDocument": {"exists": True}}


def delete(path):
    return {"delete": f"{ROOT}/{path}"}


def commit(token, *writes):
    return call("POST", f"{DOCS}:commit", {"writes": list(writes)}, token)[0]


def query(token, collection, field, op, value):
    body = {"structuredQuery": {"from": [{"collectionId": collection}], "where": {
        "fieldFilter": {"field": {"fieldPath": field}, "op": op, "value": encode(value)}}}}
    status, rows = call("POST", f"{DOCS}:runQuery", body, token)
    return status, sum("document" in r for r in rows) if status == 200 else 0


class Person:
    def __init__(self, role, prefix, name):
        account = sign_up()
        self.id, self.name = account["localId"], name
        self.phone = f"+92{prefix}{uuid.uuid4().int % 10**7:07d}"
        assert register(account, self.phone, account["idToken"], role=role, fullName=name) == 200
        if role == "provider":
            assert commit(account["idToken"], put(f"provider_profiles/{self.id}", {
                "userId": self.id, "displayName": name, "categoryId": "electrician", "reviewCount": 0,
                "completedJobsCount": 0, "ratingAggregate": 0, "isListed": False})) == 200
        self.token = verify_email(account, account["idToken"])
        writes = [patch(f"users/{self.id}", {"emailVerified": True, "accountStatus": "active"})]
        if role == "provider":
            writes += [patch(f"provider_profiles/{self.id}", {"isListed": True}),
                       put(f"provider_contacts/{self.id}", {"providerId": self.id, "phone": self.phone})]
        assert commit(self.token, *writes) == 200


def booking(c, p, bid, **changes):
    return {
        "id": bid, "bookingCode": "FM-TEST01", "customerId": c.id, "customerName": c.name, "customerPhone": c.phone,
        "providerId": p.id, "providerName": p.name, "categoryId": "electrician",
        "description": "Main switch keeps tripping", "photoNotes": [], "notes": "", "specialInstructions": "",
        "addressSnapshot": "12 Test Street", "areaLabel": "Lahore", "preferredStart": now(days=1),
        "durationEstimateMinutes": 90, "estimatedTravelChargePkr": 0, "urgent": False,
        "status": "pendingProviderResponse", "expiresAt": now(hours=24), "checkInStatus": "notArrived",
        "providerArrivedAt": None, "customerConfirmedArrivalAt": None, "arrivalDisputeReason": None,
        "startedAt": None, "completedAt": None, "cancelledById": None, "cancellationReason": None,
        "acceptedPricePkr": None, "acceptedProposalId": None, "rescheduleRequest": None,
        "createdAt": now(), "updatedAt": now(), **changes,
    }


def request(c, p, **changes):
    bid = f"bk-{uuid.uuid4()}"
    data = booking(c, p, bid, **changes)
    link = put(f"booking_links/{c.id}_{p.id}", {"customerId": c.id, "providerId": p.id, "bookingId": bid})
    return bid, data, commit(c.token, put(f"bookings/{bid}", data), link)


def slot(data, **changes):
    start = changes.get("start", data["preferredStart"])
    return put(f"busy_slots/{data['id']}", {"providerId": data["providerId"], "start": start,
                                            "end": start + timedelta(minutes=90), **changes})


def step(bid, status, **fields):
    return patch(f"bookings/{bid}", {"status": status, "updatedAt": now(), **fields})


def main():
    c, p, other = Person("customer", "303", "Sana Customer"), Person("provider", "304", "Ali Provider"), Person("customer", "305", "Other Person")
    rival = Person("provider", "306", "Rival Provider")

    print("Sending a request")
    contact = f"provider_contacts/{p.id}"
    check("provider phone is hidden before a request", read(contact, c.token), 403)
    for name, change in {
        "already confirmed": {"status": "confirmed"},
        "with a price": {"acceptedPricePkr": 1},
        "in someone else's name": {"customerId": other.id},
        "with a false name": {"customerName": "Fake"},
        "with a false phone": {"customerPhone": "+923000000000"},
        "in the past": {"preferredStart": now(days=-1)},
        "too far ahead": {"preferredStart": now(days=60)},
        "that never expires": {"expiresAt": now(days=90)},
        "for the wrong service": {"categoryId": "plumber"},
        "with unknown fields": {"extra": True},
    }.items():
        check(f"request {name} is refused", request(c, p, **change)[2], 403)
    check("a provider cannot send a request", request(p, rival)[2], 403)
    check("provider contact link needs a booking", commit(c.token, put(f"booking_links/{c.id}_{p.id}", {"customerId": c.id, "providerId": p.id, "bookingId": "none"})), 403)
    bid, data, status = request(c, p)
    path, parties = f"bookings/{bid}", [c.id, p.id]
    check("a proper request is accepted", status, 200)
    check("provider phone is visible after the request", read(contact, c.token), 200)
    check("and still hidden from others", read(contact, other.token), 403)
    check("both parties can read it", (read(path, c.token), read(path, p.token)), (200, 200))
    check("others cannot read it", (read(path, other.token), read(path, rival.token)), (403, 403))
    check("provider lists own bookings", query(p.token, "bookings", "providerId", "EQUAL", p.id), (200, 1))
    check("others cannot list them", query(other.token, "bookings", "providerId", "EQUAL", p.id)[0], 403)
    check("nobody can delete it", commit(c.token, delete(path)), 403)

    print("Events and notifications")
    event = {"id": "e", "bookingId": bid, "actorId": c.id, "actorName": c.name, "eventType": "created", "summary": "Sent", "participants": parties, "createdAt": now()}
    eid = f"booking_events/{uuid.uuid4()}"
    check("own event is saved", commit(c.token, put(eid, event)), 200)
    check("event in another name is refused", commit(c.token, put(f"booking_events/{uuid.uuid4()}", {**event, "actorId": p.id})), 403)
    check("event with extra readers is refused", commit(c.token, put(f"booking_events/{uuid.uuid4()}", {**event, "participants": [*parties, other.id]})), 403)
    check("event cannot be rewritten", commit(c.token, patch(eid, {"summary": "Changed"})), 403)
    check("provider lists events", query(p.token, "booking_events", "participants", "ARRAY_CONTAINS", p.id), (200, 1))
    notice = {"id": "n", "userId": p.id, "type": "newBookingRequest", "title": "New", "body": "Request", "relatedEntityId": bid, "readAt": None, "createdAt": now()}
    nid = f"notifications/{uuid.uuid4()}"
    check("other party is notified", commit(c.token, put(nid, notice)), 200)
    check("strangers cannot notify", commit(other.token, put(f"notifications/{uuid.uuid4()}", notice)), 403)
    check("a stranger cannot be notified", commit(c.token, put(f"notifications/{uuid.uuid4()}", {**notice, "userId": other.id})), 403)
    check("admin warnings cannot be faked", commit(c.token, put(f"notifications/{uuid.uuid4()}", {**notice, "type": "warningIssued"})), 403)
    check("receiver marks it read", commit(p.token, patch(nid, {"readAt": now()})), 200)
    check("receiver cannot change the text", commit(p.token, patch(nid, {"title": "X"})), 403)

    print("Accepting")
    check("customer cannot confirm it", commit(c.token, step(bid, "confirmed"), slot(data)), 403)
    check("another provider cannot confirm it", commit(rival.token, step(bid, "confirmed"), slot(data)), 403)
    check("confirming needs a reserved time", commit(p.token, step(bid, "confirmed")), 403)
    check("the reserved time must match", commit(p.token, step(bid, "confirmed"), slot(data, start=now(days=2))), 403)
    check("steps cannot be skipped", commit(p.token, step(bid, "completed", completedAt=now())), 403)
    check("provider cannot change the address", commit(p.token, step(bid, "confirmed", addressSnapshot="Elsewhere"), slot(data)), 403)
    check("provider confirms", commit(p.token, step(bid, "confirmed"), slot(data)), 200)
    check("customers can see the time is taken", query(other.token, "busy_slots", "providerId", "EQUAL", p.id), (200, 1))
    check("others cannot free the time", commit(other.token, delete(f"busy_slots/{bid}")), 403)
    check("nor can the provider while confirmed", commit(p.token, delete(f"busy_slots/{bid}")), 403)
    check("a fake reserved time is refused", commit(p.token, slot({**data, "id": "fake"})), 403)

    print("Rescheduling")
    new_start = now(days=3)
    ask = {"id": "r", "proposedById": c.id, "proposedByRole": "customer", "proposedStart": new_start, "reason": "Busy", "status": "pending", "createdAt": now(), "respondedAt": None}
    change = lambda r, **f: patch(path, {"rescheduleRequest": r, "updatedAt": now(), **f})
    yes = {**ask, "status": "accepted", "respondedAt": now()}
    check("cannot ask in the other's name", commit(p.token, change(ask)), 403)
    check("customer asks for a new time", commit(c.token, change(ask)), 200)
    check("customer cannot accept own request", commit(c.token, change(yes, preferredStart=new_start), slot(data, start=new_start)), 403)
    check("provider cannot pick another time", commit(p.token, change(yes, preferredStart=now(days=5)), slot(data, start=now(days=5))), 403)
    check("the reserved time must move too", commit(p.token, change(yes, preferredStart=new_start)), 403)
    check("provider accepts the new time", commit(p.token, change(yes, preferredStart=new_start), slot(data, start=new_start)), 200)

    print("Arrival and work")
    check("customer cannot confirm an arrival first", commit(c.token, patch(path, {"checkInStatus": "customerConfirmed", "updatedAt": now()})), 403)
    check("provider arrives", commit(p.token, step(bid, "providerArrived", checkInStatus="providerReportedArrived", providerArrivedAt=now())), 200)
    check("provider cannot confirm for the customer", commit(p.token, patch(path, {"checkInStatus": "customerConfirmed", "updatedAt": now()})), 403)
    check("customer confirms the arrival", commit(c.token, patch(path, {"checkInStatus": "customerConfirmed", "customerConfirmedArrivalAt": now(), "updatedAt": now()})), 200)
    check("work starts", commit(p.token, step(bid, "inProgress", startedAt=now())), 200)
    check("no cancelling during work", commit(c.token, step(bid, "cancelled", cancelledById=c.id, cancellationReason="Changed my mind"), delete(f"busy_slots/{bid}")), 403)

    print("Price")
    offer = {"id": "x", "bookingId": bid, "providerId": p.id, "serviceVisitPkr": 500, "laborWorkPkr": 2000, "travelChargePkr": 100, "discountAmountPkr": 100, "note": "", "status": "pending", "proposedAt": now(), "respondedAt": None, "participants": parties}
    first, second = f"price_proposals/{uuid.uuid4()}", f"price_proposals/{uuid.uuid4()}"
    accept = lambda doc, price, status="accepted": [patch(doc, {"status": status, "respondedAt": now()}), patch(path, {"acceptedPricePkr": price, "acceptedProposalId": doc.split("/")[1], "updatedAt": now()})]
    check("customer cannot propose a price", commit(c.token, put(first, offer)), 403)
    check("a pre-accepted price is refused", commit(p.token, put(first, {**offer, "status": "accepted"})), 403)
    check("a negative charge is refused", commit(p.token, put(first, {**offer, "laborWorkPkr": -1})), 403)
    check("provider proposes a price", commit(p.token, put(first, offer)), 200)
    check("provider cannot accept it", commit(p.token, *accept(first, 2500)), 403)
    check("provider replaces it", commit(p.token, patch(first, {"status": "superseded", "respondedAt": now()}), put(second, {**offer, "laborWorkPkr": 2500})), 200)
    check("the old price cannot be accepted", commit(c.token, *accept(first, 2500)), 403)
    check("customer cannot lower the price", commit(c.token, *accept(second, 1)), 403)
    check("a price needs an accepted proposal", commit(c.token, accept(second, 3000)[1]), 403)
    check("an accepted proposal needs a price", commit(c.token, accept(second, 3000)[0]), 403)
    check("amounts cannot be edited", commit(p.token, patch(second, {"laborWorkPkr": 9000})), 403)
    cash = {"id": bid, "bookingId": bid, "method": "cash", "amountPkr": 3000, "participants": parties}
    pay = {**cash, "payerId": c.id, "payeeId": p.id, "status": "recordedCash"}
    record = lambda **f: [put(f"payments/{bid}", {**pay, **f}), put(f"receipts/{bid}", {**cash, "amountPkr": f.get("amountPkr", 3000)})]
    check("no payment before an accepted price", commit(p.token, *record()), 403)
    check("customer accepts the price", commit(c.token, *accept(second, 3000)), 200)

    print("Payment")
    check("customer cannot record a payment", commit(c.token, *record()), 403)
    check("a different amount is refused", commit(p.token, *record(amountPkr=5000)), 403)
    check("a fake digital payment is refused", commit(p.token, *record(method="digital", status="verifiedDigital")), 403)
    check("a payment needs a receipt", commit(p.token, record()[0]), 403)
    check("provider records the cash", commit(p.token, *record()), 200)
    check("it cannot be recorded twice", commit(p.token, *record()), 403)
    check("customer lists receipts", query(c.token, "receipts", "participants", "ARRAY_CONTAINS", c.id), (200, 1))
    check("others cannot read the receipt", read(f"receipts/{bid}", other.token), 403)

    print("Finishing and review")
    profile = f"provider_profiles/{p.id}"
    review = {"id": bid, "bookingId": bid, "customerId": c.id, "customerName": c.name, "providerId": p.id, "rating": 4, "comment": "Good", "moderationStatus": "approved", "createdAt": now(), "updatedAt": None}
    rate = lambda who, average=4.0, count=1, **f: commit(who.token, put(f"reviews/{bid}", {**review, **f}), patch(profile, {"ratingAggregate": average, "reviewCount": count, "lastReviewId": bid}))
    job = lambda n: patch(profile, {"completedJobsCount": n, "lastCompletedBookingId": bid})
    done = step(bid, "completed", completedAt=now())
    check("no review before the work is done", rate(c), 403)
    check("job count needs a finished booking", commit(p.token, job(1)), 403)
    check("two jobs for one booking are refused", commit(p.token, done, delete(f"busy_slots/{bid}"), job(2)), 403)
    check("provider finishes", commit(p.token, done, delete(f"busy_slots/{bid}"), job(1)), 200)
    check("the same booking is not counted again", commit(p.token, job(2)), 403)
    check("provider cannot review", rate(p, customerId=p.id), 403)
    check("others cannot review", rate(other, customerId=other.id), 403)
    check("six stars are refused", rate(c, 6.0, rating=6), 403)
    check("a false average is refused", rate(c, 5.0), 403)
    check("a review must update the average", commit(c.token, put(f"reviews/{bid}", review)), 403)
    check("customer reviews", rate(c), 200)
    check("a second review is refused", rate(c, 4.0, 2), 403)
    check("everyone can read reviews", query(other.token, "reviews", "providerId", "EQUAL", p.id), (200, 1))

    print("Rejecting, cancelling and expiry")
    b2, d2, _ = request(c, p)
    check("customer cannot reject", commit(c.token, step(b2, "rejected", cancellationReason="No")), 403)
    check("provider rejects", commit(p.token, step(b2, "rejected", cancellationReason="Too far")), 200)
    check("a rejected request stays closed", commit(p.token, step(b2, "confirmed"), slot(d2)), 403)
    b3, d3, _ = request(c, p)
    assert commit(p.token, step(b3, "confirmed"), slot(d3)) == 200
    cancel = lambda who, by=None: step(b3, "cancelled", cancelledById=(by or who).id, cancellationReason="Not needed now", rescheduleRequest=None)
    free = delete(f"busy_slots/{b3}")
    check("others cannot cancel", commit(other.token, cancel(other), free), 403)
    check("cannot cancel in the other's name", commit(c.token, cancel(c, p), free), 403)
    check("cancelling must free the time", commit(c.token, cancel(c)), 403)
    check("customer cancels and frees the time", commit(c.token, cancel(c), free), 200)
    import time
    b4, d4, status = request(c, p, expiresAt=now(seconds=3))
    assert status == 200
    time.sleep(4)
    check("an expired request cannot be confirmed", commit(p.token, step(b4, "confirmed"), slot(d4)), 403)

    print("Reports")
    dispute = {"id": "d", "bookingId": bid, "reporterId": c.id, "description": "A problem", "status": "open", "adminResolution": None}
    check("a party can file a complaint", commit(c.token, put(f"complaints_disputes/{uuid.uuid4()}", dispute)), 200)
    check("others cannot", commit(other.token, put(f"complaints_disputes/{uuid.uuid4()}", {**dispute, "reporterId": other.id})), 403)
    noshow = {"id": "s", "bookingId": bid, "reporterId": p.id, "reportedUserId": c.id, "reason": "Nobody home", "reviewStatus": "submitted", "adminFinding": None, "warningIssuedAt": None}
    check("a party can report a no-show", commit(p.token, put(f"no_show_reports/{uuid.uuid4()}", noshow)), 200)
    check("a stranger cannot be reported", commit(p.token, put(f"no_show_reports/{uuid.uuid4()}", {**noshow, "reportedUserId": other.id})), 403)
    check("a finding cannot be pre-filled", commit(p.token, put(f"no_show_reports/{uuid.uuid4()}", {**noshow, "reviewStatus": "confirmed"})), 403)

    print(f"\n{'ALL PASSED' if base.failures == 0 else f'{base.failures} FAILED'}")
    return 1 if base.failures else 0


if __name__ == "__main__":
    sys.exit(main())
