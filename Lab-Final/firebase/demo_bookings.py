"""Adds demo bookings between the demo accounts, in every stage.

Run demo_accounts.py first, then:
  python firebase/demo_bookings.py             the real project (asks first)
  python firebase/demo_bookings.py --emulator  the local emulators

Every step is saved while signed in as the customer or provider who would do it
in the app, so the security rules check it like a real booking. It is safe to
run again: finished steps are skipped. Unanswered requests expire after 24
hours, so running it on another day adds two fresh ones.
"""

import sys
from datetime import datetime, timedelta, timezone

import demo_accounts as demo
from demo_accounts import DOCS, EMULATOR, ROOT_DOC, call

TODAY = datetime.now(timezone.utc).strftime("%m%d")
LABELS = {"electrician": "Electrician", "plumber": "Plumber", "acTechnician": "AC Technician", "carpenter": "Carpenter"}
PROVIDERS = {row[0]: row for row in demo.PROVIDERS}
CUSTOMERS = {row[0]: row for row in demo.CUSTOMERS}

# key, customer, provider, final stage, starts in (hours), problem, labour, stars, comment
BOOKINGS = [
    ("01", "ahmed", "ali", "completed", 1, "Main breaker trips whenever the iron or water motor is switched on.", 1700, 5, "Found the faulty breaker quickly and explained the price before starting."),
    ("02", "sana", "usman", "completed", 1, "Kitchen sink pipe is leaking and water collects under the cabinet.", 1200, 4, "Leak is fixed. Came a little late but the work is clean."),
    ("03", "fatima", "imran", "completed", 2, "Bedroom AC is running but the room does not get cool at all.", 3500, 5, "AC cools properly again after the service and gas refill."),
    ("04", "sana", "rehan", "completed", 2, "Main door lock is jammed and the hinges make a loud noise.", 1500, 4, "Lock and hinges both work well now."),
    ("05", "fatima", "ali", "completed", 3, "Two ceiling fans run very slowly and one makes a humming noise.", 1100, 4, "Good work, both fans are back to normal speed."),
    ("06", "ahmed", "zubair", "inProgress", 2, "Water drips from the indoor AC unit onto the wall when it is on.", 1800, None, None),
    ("07", "sana", "hamza", "confirmed", 5 * 24, "Need three new sockets and a light point in the study room.", None, None, None),
    ("08", "ahmed", "kashif", "confirmed", 8 * 24, "Bathroom drain is blocked and water stands in the shower area.", None, None, None),
    ("09", "fatima", "nadeem", "cancelled", 3 * 24, "Wardrobe door came off its rail and does not slide any more.", None, None, None),
    ("10", "ahmed", "imran", "rejected", 2 * 24, "Need a new 1.5 ton inverter AC installed on the second floor.", None, None, None),
    (f"{TODAY}a", "fatima", "usman", "pending", 2 * 24, "Geyser does not heat the water and the pilot flame goes out.", None, None, None),
    (f"{TODAY}b", "sana", "ali", "pending", 3 * 24, "UPS does not take over the lights and fans during load shedding.", None, None, None),
]


def now(**delta):
    return (datetime.now(timezone.utc) + timedelta(**delta)).replace(microsecond=0)


def encode(v):
    if isinstance(v, datetime):
        return {"timestampValue": v.isoformat().replace("+00:00", "Z")}
    if isinstance(v, list):
        return {"arrayValue": {"values": [encode(x) for x in v]}}
    return demo.encode(v)


def decode(v):
    kind, value = next(iter(v.items()))
    if kind == "timestampValue":
        return datetime.fromisoformat(value.replace("Z", "+00:00"))
    return {"integerValue": int, "doubleValue": float}.get(kind, lambda x: x)(value)


def put(path, data):
    return {"update": {"name": f"{ROOT_DOC}/{path}", "fields": {k: encode(v) for k, v in data.items()}}}


def patch(path, data):
    return {**put(path, data), "updateMask": {"fieldPaths": list(data)}, "currentDocument": {"exists": True}}


class Person:
    def __init__(self, role, key, name, phone, token):
        self.role, self.key, self.name, self.phone, self.token = role, key, name, phone, token
        self.id = f"demo-{role}-{key}"

    def get(self, path):
        status, body = call("GET", f"{DOCS}/{path}", token=self.token)
        return {k: decode(v) for k, v in body.get("fields", {}).items()} if status == 200 else None

    def save(self, *writes):
        status, body = call("POST", f"{DOCS}:commit", {"writes": list(writes)}, self.token)
        if status != 200:
            sys.exit(f"The database refused a change: {body.get('error', {}).get('message', status)}")


def run(row, customer, provider):
    key, _, _, target, hours, problem, labour, stars, comment = row
    bid, code = f"demo-bk-{key}", f"FM-D{key.upper()}"
    path, slot = f"bookings/{bid}", f"busy_slots/{bid}"
    _, _, category, _, _, _, _, visit, _, _, _ = PROVIDERS[provider.key]
    home = CUSTOMERS[customer.key]
    parties = [customer.id, provider.id]
    record = {"bookingId": bid, "participants": parties}

    def event(who, kind, summary, reason=None):
        eid = f"{bid}-{kind}"
        return put(f"booking_events/{eid}", {
            **record, "id": eid, "actorId": who.id, "actorName": who.name, "eventType": kind, "summary": summary,
            "reason": reason, "oldValue": None, "newValue": None, "createdAt": now()})

    def move(status, **fields):
        return patch(path, {"status": status, "updatedAt": now(), **fields})

    b = customer.get(path)
    if b is None:
        # A round time of day for later visits; soon for those already handled.
        start = now(hours=hours)
        if hours >= 24:
            start = start.replace(hour=6, minute=0, second=0)  # 11 AM in Pakistan
        customer.save(put(path, {
            "id": bid, "bookingCode": code, "customerId": customer.id, "customerName": customer.name,
            "customerPhone": customer.phone, "providerId": provider.id, "providerName": provider.name,
            "categoryId": category, "description": problem, "photoNotes": [], "notes": "Demo booking",
            "specialInstructions": "", "addressSnapshot": home[3], "areaLabel": home[2], "preferredStart": start,
            "durationEstimateMinutes": 90, "estimatedTravelChargePkr": 100, "urgent": False,
            "status": "pendingProviderResponse", "expiresAt": now(hours=24), "checkInStatus": "notArrived",
            "providerArrivedAt": None, "customerConfirmedArrivalAt": None, "arrivalDisputeReason": None,
            "startedAt": None, "completedAt": None, "cancelledById": None, "cancellationReason": None,
            "acceptedPricePkr": None, "acceptedProposalId": None, "rescheduleRequest": None,
            "createdAt": now(), "updatedAt": now(),
        }), put(f"booking_links/{customer.id}_{provider.id}", {
            "customerId": customer.id, "providerId": provider.id, "bookingId": bid,
        }), event(customer, "created", f"Booking request submitted (#{code})."))
        b = customer.get(path)

    status = b["status"]
    if target == "pending":
        return
    if target == "rejected":
        if status == "pendingProviderResponse":
            why = "Fully booked on this date."
            provider.save(move("rejected", cancellationReason=why), event(provider, "rejected", "Provider declined request.", why))
        return
    if status == "pendingProviderResponse":
        start = b["preferredStart"]
        provider.save(move("confirmed"), put(slot, {"providerId": provider.id, "start": start, "end": start + timedelta(minutes=90)}),
                      event(provider, "accepted", "Provider accepted booking request. Status is now Confirmed."))
        status = "confirmed"
    if target == "confirmed":
        return
    if target == "cancelled":
        if status == "confirmed":
            why = "Travelling that week, will book again later."
            customer.save(move("cancelled", cancelledById=customer.id, cancellationReason=why, rescheduleRequest=None),
                          {"delete": f"{ROOT_DOC}/{slot}"},
                          event(customer, "cancelled", f"Booking cancelled by {customer.name}.", why))
        return

    if status == "confirmed":
        provider.save(move("providerArrived", checkInStatus="providerReportedArrived", providerArrivedAt=now()),
                      event(provider, "providerArrived", "Provider recorded arrival. Customer prompted to confirm (non-blocking)."))
        status = "providerArrived"
    if status == "providerArrived":
        if customer.get(path)["checkInStatus"] == "providerReportedArrived":
            customer.save(patch(path, {"checkInStatus": "customerConfirmed", "customerConfirmedArrivalAt": now(), "updatedAt": now()}),
                          event(customer, "arrivalConfirmed", "Customer confirmed provider arrival."))
        provider.save(move("inProgress", startedAt=now()), event(provider, "serviceStarted", "Service work started."))
        status = "inProgress"

    total, offer = visit + labour + 100, f"{bid}-price"
    if customer.get(f"price_proposals/{offer}") is None:
        provider.save(put(f"price_proposals/{offer}", {
            **record, "id": offer, "providerId": provider.id, "serviceVisitPkr": visit, "laborWorkPkr": labour,
            "travelChargePkr": 100, "discountAmountPkr": 0, "note": "Includes visit, labour and small parts.",
            "status": "pending", "proposedAt": now(), "respondedAt": None,
        }), event(provider, "priceProposed", f"Proposed final price Rs. {total} (requires explicit customer approval)."))
    if target == "inProgress":
        return  # The customer still has a price to approve.
    if not customer.get(path)["acceptedPricePkr"]:
        customer.save(patch(f"price_proposals/{offer}", {"status": "accepted", "respondedAt": now()}),
                      patch(path, {"acceptedPricePkr": total, "acceptedProposalId": offer, "updatedAt": now()}),
                      event(customer, "priceAccepted", f"Customer approved final price Rs. {total}."))
    profile = f"provider_profiles/{provider.id}"
    if status == "inProgress":
        jobs = provider.get(profile)["completedJobsCount"]
        provider.save(move("completed", completedAt=now()), {"delete": f"{ROOT_DOC}/{slot}"},
                      patch(profile, {"completedJobsCount": jobs + 1, "lastCompletedBookingId": bid}),
                      event(provider, "serviceCompleted", "Service marked completed. Cash receipt and customer review now enabled."))
    if provider.get(f"payments/{bid}") is None:
        number = code.replace("FM-", "")
        receipt = f"RCPT-{now().year}-{number}"
        cash = {**record, "bookingCode": code, "method": "cash", "amountPkr": total}
        provider.save(put(f"payments/{bid}", {
            **cash, "id": bid, "payerId": customer.id, "payerName": customer.name, "payeeId": provider.id,
            "payeeName": provider.name, "gateway": "Cash Receipt", "gatewayReference": f"CASH-{number}",
            "status": "recordedCash", "createdAt": now(), "verifiedAt": None, "recordedById": provider.id,
        }), put(f"receipts/{bid}", {
            **cash, "id": bid, "paymentId": bid, "receiptNumber": receipt, "customerName": customer.name,
            "providerName": provider.name, "serviceLabel": LABELS[category], "statusLabel": "Paid (Cash)", "issuedAt": now(),
        }), event(provider, "paymentRecorded", f"Cash payment of Rs. {total} recorded; receipt {receipt} issued."))
    if customer.get(f"reviews/{bid}") is None:
        old = customer.get(profile)
        count = old["reviewCount"] + 1
        average = (old["ratingAggregate"] * old["reviewCount"] + stars) / count
        customer.save(put(f"reviews/{bid}", {
            "id": bid, "bookingId": bid, "customerId": customer.id, "customerName": customer.name,
            "providerId": provider.id, "rating": stars, "comment": comment, "moderationStatus": "approved",
            "createdAt": now(), "updatedAt": None,
        }), patch(profile, {"ratingAggregate": float(average), "reviewCount": count, "lastReviewId": bid}),
            event(customer, "reviewSubmitted", f"Customer submitted a {stars}-star review."))
    complaint = f"{bid}-complaint"
    if key == "02" and customer.get(f"complaints_disputes/{complaint}") is None:
        customer.save(put(f"complaints_disputes/{complaint}", {
            "id": complaint, "bookingId": bid, "bookingCode": code, "reporterId": customer.id,
            "reporterName": customer.name, "category": "serviceQuality",
            "description": "The cabinet floor was left wet after the repair. Please ask the provider to check it.",
            "attachmentNote": None, "status": "open", "adminResolution": None, "createdAt": now(), "resolvedAt": None,
        }), event(customer, "disputeFiled", "Dispute filed: Service Quality Issue (awaiting Admin review)."))


def main():
    accounts, passwords = demo.accounts(), demo.read_passwords()
    if EMULATOR:
        passwords = {a["email"]: "Emu-demo-1" for a in accounts}
    if not passwords:
        sys.exit("Run demo_accounts.py add first.")
    if not EMULATOR:
        print(f"Project: {demo.PROJECT}. This will add {len(BOOKINGS)} demo bookings with payments, reviews and one complaint.")
        if input("Type yes to continue: ").strip().lower() != "yes":
            sys.exit("Nothing was changed.")
    people = {}
    for a in accounts:
        key = a["uid"].split("-")[-1]
        people[a["role"], key] = Person(a["role"], key, a["name"], a["phone"], demo.sign_in(a, passwords))
    for row in BOOKINGS:
        customer, provider = people["customer", row[1]], people["provider", row[2]]
        run(row, customer, provider)
        print(f"{row[3]:<11} {customer.name} and {provider.name}")
    print("Done.")


if __name__ == "__main__":
    main()
