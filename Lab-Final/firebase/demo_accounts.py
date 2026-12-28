"""Adds demo providers and customers to FixMate, or hides the providers again.

  python firebase/demo_accounts.py add             the real project (asks first)
  python firebase/demo_accounts.py hide            takes the providers off the list
  python firebase/demo_accounts.py add --emulator  the local emulators

The logins are created with the Firebase CLI (`firebase login` must be done).
Everything else is saved while signed in as each demo account, so the security
rules check it like any sign-up. Ratings and job counts start at 0: they can
only come from real bookings. Uses only the Python standard library.
"""

import base64
import hashlib
import json
import os
import secrets
import shutil
import string
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOGINS = ROOT.parent / "FixMate_demo_accounts.txt"
EMULATOR = "--emulator" in sys.argv
OPTIONS = json.loads((ROOT / "config/firebase_online.json").read_text(encoding="utf-8"))
PROJECT = "demo-fixmate-dev" if EMULATOR else OPTIONS["FIREBASE_PROJECT_ID"]
KEY = "demo" if EMULATOR else OPTIONS["FIREBASE_API_KEY_WEB"]
IDENTITY = ("http://127.0.0.1:9099/" if EMULATOR else "https://") + "identitytoolkit.googleapis.com/v1"
ROOT_DOC = f"projects/{PROJECT}/databases/(default)/documents"
DOCS = ("http://127.0.0.1:8080" if EMULATOR else "https://firestore.googleapis.com") + f"/v1/{ROOT_DOC}"

# Numbers start with 0379, which no Pakistani network is known to use, so that
# a call from the app should not reach a stranger.
PROVIDERS = [
    # id, name, category, area, other areas, years, start, visit, km, skills, about
    ("ali", "Ali Raza", "electrician", "Johar Town", ["Wapda Town", "Faisal Town", "Model Town"], 8, 800, 500, 2.3,
     ["Wiring", "Breaker Panel", "UPS Setup", "Fan Repair"], "Home wiring, breaker and DB board faults, fans, and UPS or inverter setups."),
    ("hamza", "Hamza Tariq", "electrician", "Gulberg III", ["Garden Town", "Model Town", "Cantt"], 4, 600, 350, 4.6,
     ["Switches & Sockets", "Lighting", "Fan Repair", "Short Circuit"], "Switches, sockets, lights and short circuit faults for homes and shops."),
    ("usman", "Usman Ghani", "plumber", "Model Town", ["Garden Town", "Johar Town", "Gulberg III"], 6, 700, 450, 3.1,
     ["Leak Repair", "Water Motor", "Geyser", "Pipe Fitting"], "Leak repair, kitchen and bathroom fittings, water motors and geysers."),
    ("kashif", "Kashif Mehmood", "plumber", "Wapda Town", ["Johar Town", "Valencia Town", "Township"], 11, 900, 500, 5.2,
     ["Drain Cleaning", "Water Tank", "Bathroom Fitting", "Leak Repair"], "Blocked drains, water tanks and complete bathroom fitting work."),
    ("imran", "Imran Shah", "acTechnician", "DHA Phase 5", ["DHA Phase 6", "Cantt", "Gulberg III"], 9, 1200, 600, 6.0,
     ["AC Servicing", "Gas Refill", "Inverter PCB", "Installation"], "Split and inverter AC installation, servicing, cooling faults and gas refill."),
    ("zubair", "Zubair Aslam", "acTechnician", "Johar Town", ["Wapda Town", "Model Town", "Faisal Town"], 5, 1000, 500, 1.9,
     ["AC Servicing", "Water Leakage", "Installation"], "AC servicing, water leakage and installation before the summer rush."),
    ("rehan", "Rehan Butt", "carpenter", "Garden Town", ["Model Town", "Gulberg III", "Johar Town"], 12, 900, 400, 3.8,
     ["Door Locks", "Cabinets", "Hinges", "Furniture Repair"], "Doors, locks, kitchen cabinets and furniture repair."),
    ("nadeem", "Nadeem Akhtar", "carpenter", "Cantt", ["DHA Phase 5", "Gulberg III", "Garden Town"], 7, 750, 350, 5.5,
     ["Wardrobes", "Bed Repair", "Door Fitting", "Polish"], "Wardrobes, beds, door fitting and wood polish."),
]
CUSTOMERS = [
    ("ahmed", "Ahmed Khan", "Johar Town", "House 14, Block F, Johar Town, Lahore"),
    ("sana", "Sana Malik", "Model Town", "House 52, Block C, Model Town, Lahore"),
    ("fatima", "Fatima Noor", "Gulberg III", "Flat 6, Main Boulevard, Gulberg III, Lahore"),
]
COLORS = {"electrician": (0xFF0A6F55, 0xFF153F3B), "plumber": (0xFF1E6A85, 0xFF123F52),
          "acTechnician": (0xFF0D7A5E, 0xFF0C362E), "carpenter": (0xFF8A5A2B, 0xFF4A2F17)}


def call(method, url, body=None, token=None):
    headers = {"Content-Type": "application/json", **({"Authorization": f"Bearer {token}"} if token else {})}
    data = None if body is None else json.dumps(body).encode()
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data, headers, method=method), timeout=30) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as err:
        return err.code, json.loads(err.read() or b"{}")
    except urllib.error.URLError as err:
        sys.exit(f"Could not reach the server ({err.reason}). Check the internet and run this again.")


def encode(v):
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, float):
        return {"doubleValue": v}
    if v is None:
        return {"nullValue": None}
    if isinstance(v, list):
        return {"arrayValue": {"values": [encode(x) for x in v]}}
    if isinstance(v, dict):
        return {"mapValue": {"fields": {k: encode(x) for k, x in v.items()}}}
    return {"stringValue": v}


def commit(token, sets=(), updates=()):
    """One batch: whole documents in `sets`, single fields in `updates`."""
    writes = [{"update": {"name": f"{ROOT_DOC}/{p}", "fields": encode(d)["mapValue"]["fields"]}} for p, d in sets]
    writes += [{"update": {"name": f"{ROOT_DOC}/{p}", "fields": encode(d)["mapValue"]["fields"]},
                "updateMask": {"fieldPaths": list(d)}} for p, d in updates]
    status, body = call("POST", f"{DOCS}:commit", {"writes": writes}, token)
    if status != 200:
        sys.exit(f"The database refused a change: {body.get('error', {}).get('message', status)}")


def accounts():
    rows = [("provider", *row[:2]) for row in PROVIDERS] + [("customer", *row[:2]) for row in CUSTOMERS]
    return [{"uid": f"demo-{role}-{key}", "role": role, "name": name, "email": f"demo.{key}@example.com",
             "phone": f"+92379{4180260 + i * 137}"} for i, (role, key, name) in enumerate(rows)]


def read_passwords():
    if EMULATOR or not LOGINS.exists():
        return {}
    lines = [line.split("|") for line in LOGINS.read_text(encoding="utf-8").splitlines() if "|" in line]
    return {cells[2].strip(): cells[3].strip() for cells in lines if len(cells) == 4 and "@" in cells[2]}


def create_logins(people, passwords):
    users = []
    for p in people:
        pw = passwords[p["email"]]
        users.append({"localId": p["uid"], "email": p["email"], "emailVerified": True, "displayName": p["name"],
                      "passwordHash": base64.b64encode(hashlib.sha256(pw.encode()).digest()).decode()})
    if EMULATOR:
        for u in users:
            u["salt"] = "demo"
            u["passwordHash"] = f"fakeHash:salt=demo:password={passwords[u['email']]}"
        status, body = call("POST", f"{IDENTITY}/projects/{PROJECT}/accounts:batchCreate", {"users": users}, "owner")
        if status != 200 or body.get("error"):
            sys.exit(f"Emulator refused the logins: {body}")
        return
    cli = shutil.which("firebase") or sys.exit("The Firebase CLI was not found.")
    folder = tempfile.mkdtemp()
    try:
        file = os.path.join(folder, "users.json")
        Path(file).write_text(json.dumps({"users": users}), encoding="utf-8")
        done = subprocess.run([cli, "auth:import", file, "--hash-algo=SHA256", "--rounds=1", "--project", PROJECT],
                              cwd=ROOT / "firebase")
    finally:
        shutil.rmtree(folder, ignore_errors=True)
    if done.returncode:
        sys.exit("Firebase did not create the logins. Run `firebase login` and try again.")


def sign_in(person, passwords, required=True):
    status, body = call("POST", f"{IDENTITY}/accounts:signInWithPassword?key={KEY}",
                        {"email": person["email"], "password": passwords[person["email"]], "returnSecureToken": True})
    if status != 200:
        if not required:
            return None
        sys.exit(f"Could not sign in {person['email']}: {body.get('error', {}).get('message', status)}")
    return body["idToken"]


def add(person, token):
    uid, now = person["uid"], datetime.now().isoformat()
    row = next(r for r in PROVIDERS + CUSTOMERS if uid.endswith("-" + r[0]))
    provider = person["role"] == "provider"
    area = row[3] if provider else row[2]
    address = f"{area}, Lahore" if provider else row[3]
    initials = "".join(w[0] for w in person["name"].split()[:2]).upper()
    if call("GET", f"{DOCS}/users/{uid}", token=token)[0] != 200:
        sets = [(f"users/{uid}", {
            "id": uid, "role": person["role"], "fullName": person["name"], "email": person["email"],
            "phone": person["phone"], "emailVerified": False, "phoneVerified": False,
            "accountStatus": "pendingVerification", "city": "Lahore", "address": address, "initials": initials,
            "createdAt": now, "updatedAt": now, "warningCount": 0, "photoTag": None,
        }), (f"phone_numbers/{person['phone']}", {"userId": uid})]
        if provider:
            _, _, category, _, others, years, start, visit, km, skills, about = row
            first, last = COLORS[category]
            sets += [(f"provider_profiles/{uid}", {
                "userId": uid, "displayName": person["name"], "categoryId": category, "skills": skills,
                "experienceYears": years, "description": f"{about} (Demo profile)", "startingChargePkr": start,
                "visitFeePkr": visit,
                "additionalWorkNote": "Additional materials and labor require customer approval inside FixMate.",
                "city": "Lahore", "primaryArea": area, "serviceAreas": [area, *others], "serviceRadiusKm": 10,
                "travelChargePerKmPkr": 50, "ratingAggregate": 0, "reviewCount": 0, "completedJobsCount": 0,
                "distanceKm": km, "isOnline": True, "maxAdvanceBookingDays": 14, "avgServiceDurationMinutes": 90,
                "initials": initials, "avatarStartHex": first, "avatarEndHex": last, "isListed": False,
            }), (f"provider_availability/{uid}", {
                "providerId": uid, "unavailableDatesIso": [], "bufferMinutes": 30, "minimumGapMinutes": 30,
                "travelTimeMinutes": 25,
                "weeklySchedule": [{"weekday": d, "enabled": True, "startMinutes": 540, "endMinutes": 1200}
                                   for d in range(1, 8)],
            })]
        else:
            sets.append((f"service_addresses/addr-{uid}", {
                "id": f"addr-{uid}", "ownerId": uid, "label": "Home", "area": area, "city": "Lahore",
                "formattedAddress": address, "latitude": None, "longitude": None, "isDefault": True,
            }))
        commit(token, sets)
        commit(token, updates=[(f"users/{uid}", {"emailVerified": True, "accountStatus": "active"})])
    if provider:
        commit(token, [(f"provider_contacts/{uid}", {"providerId": uid, "phone": person["phone"]})],
               [(f"provider_profiles/{uid}", {"isListed": True})])


def main():
    action = next((a for a in sys.argv[1:] if a in ("add", "hide")), None) or sys.exit(__doc__)
    people, passwords = accounts(), read_passwords()
    if not EMULATOR:
        print(f"Project: {PROJECT}. This will {action} {len(PROVIDERS)} demo providers"
              + (f" and {len(CUSTOMERS)} demo customers." if action == "add" else "."))
        if input("Type yes to continue: ").strip().lower() != "yes":
            sys.exit("Nothing was changed.")
    if action == "hide":
        if not passwords and not EMULATOR:
            sys.exit(f"{LOGINS} was not found, so the demo accounts cannot be opened.")
        for p in people:
            if p["role"] == "provider":
                if EMULATOR:
                    passwords[p["email"]] = "Emu-demo-1"
                commit(sign_in(p, passwords), updates=[(f"provider_profiles/{p['uid']}", {"isListed": False})])
                print("hidden ", p["name"])
        return
    letters = string.ascii_letters + string.digits
    for p in people:
        passwords.setdefault(p["email"], "Emu-demo-1" if EMULATOR else "".join(secrets.choice(letters) for _ in range(12)))
    if not EMULATOR:
        LOGINS.write_text("FixMate demo logins (keep private)\n\n" + "\n".join(
            f"{p['role']} | {p['name']} | {p['email']} | {passwords[p['email']]}" for p in people) + "\n", encoding="utf-8")
    # A second run only fills in what is missing.
    missing = [p for p in people if not sign_in(p, passwords, required=False)]
    if missing:
        create_logins(missing, passwords)
    for p in people:
        add(p, sign_in(p, passwords))
        print("added  ", p["role"], p["name"])
    print("Done." + ("" if EMULATOR else f" The logins are in {LOGINS}"))


if __name__ == "__main__":
    main()
