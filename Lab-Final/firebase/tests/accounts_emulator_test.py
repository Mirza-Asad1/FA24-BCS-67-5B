"""Account and security-rules checks against the LOCAL Firebase emulators.

Start the emulators first, from the `firebase` folder:
  firebase emulators:start --only auth,firestore --project demo-fixmate-dev
Then run: python tests/accounts_emulator_test.py

Uses only the Python standard library and never contacts a real project.
"""

import json
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid

PROJECT = "demo-fixmate-dev"
AUTH = "http://127.0.0.1:9099"
IDENTITY = f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts"
DOCS = (
    f"http://127.0.0.1:8080/v1/projects/{PROJECT}/databases/(default)/documents"
)

failures = 0


def call(method, url, body=None, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(url, data, headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            return response.status, json.loads(response.read() or b"{}")
    except urllib.error.HTTPError as err:
        return err.code, json.loads(err.read() or b"{}")


def check(name, actual, expected):
    global failures
    ok = actual == expected
    failures += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name}" + ("" if ok else f"  (got {actual}, expected {expected})"))


def encode(value):
    if isinstance(value, bool):
        return {"booleanValue": value}
    if isinstance(value, int):
        return {"integerValue": str(value)}
    if value is None:
        return {"nullValue": None}
    return {"stringValue": value}


def write(path, data, token, fields=None):
    """Create/replace a document, or update only `fields` when given."""
    query = "&".join(f"updateMask.fieldPaths={f}" for f in fields or [])
    url = f"{DOCS}/{path}" + (f"?{query}" if query else "")
    body = {"fields": {k: encode(v) for k, v in data.items()}}
    return call("PATCH", url, body, token)[0]


def read(path, token):
    return call("GET", f"{DOCS}/{path}", token=token)[0]


def sign_up():
    email = f"{uuid.uuid4().hex[:10]}@example.com"
    status, account = call(
        "POST",
        f"{IDENTITY}:signUp?key=demo",
        {"email": email, "password": uuid.uuid4().hex, "returnSecureToken": True},
    )
    assert status == 200, account
    return account


def refreshed_token(account):
    status, body = call(
        "POST",
        f"{AUTH}/securetoken.googleapis.com/v1/token?key=demo",
        {"grant_type": "refresh_token", "refresh_token": account["refreshToken"]},
    )
    assert status == 200, body
    return body["id_token"]


def user_doc(account, phone, **changes):
    return {
        "id": account["localId"],
        "role": "customer",
        "fullName": "Rules Test",
        "email": account["email"],
        "phone": phone,
        "emailVerified": False,
        "phoneVerified": False,
        "accountStatus": "pendingVerification",
        "city": "Lahore",
        "address": "12 Test Street",
        "initials": "RT",
        "createdAt": "2026-12-26T00:00:00.000",
        "updatedAt": "2026-12-26T00:00:00.000",
        "warningCount": 0,
        "photoTag": None,
        **changes,
    }


def verify_email(account, token):
    call("POST", f"{IDENTITY}:sendOobCode?key=demo", {"requestType": "VERIFY_EMAIL", "idToken": token})
    codes = call("GET", f"{AUTH}/emulator/v1/projects/{PROJECT}/oobCodes")[1]["oobCodes"]
    code = next(c["oobCode"] for c in codes if c["email"] == account["email"])
    call("POST", f"{IDENTITY}:update?key=demo", {"oobCode": code})
    return refreshed_token(account)


def new_phone(prefix="300"):
    return f"+92{prefix}{uuid.uuid4().int % 10**7:07d}"


def commit(token, changes):
    """Saves (path, data) pairs in one batch. None deletes; a set of fields updates only those."""
    root = f"projects/{PROJECT}/databases/(default)/documents"
    writes = []
    for path, data, *fields in changes:
        if data is None:
            writes.append({"delete": f"{root}/{path}"})
            continue
        entry = {"update": {"name": f"{root}/{path}", "fields": {k: encode(v) for k, v in data.items()}}}
        if fields:
            entry["updateMask"] = {"fieldPaths": list(data)}
        writes.append(entry)
    return call("POST", f"{DOCS}:commit", {"writes": writes}, token)[0]


def register(account, phone, token, **changes):
    """A new profile with its reserved phone number, as the app saves them."""
    uid = account["localId"]
    return commit(token, [(f"users/{uid}", user_doc(account, phone, **changes)), (f"phone_numbers/{phone}", {"userId": uid})])


def listed_query():
    return {
        "structuredQuery": {
            "from": [{"collectionId": "provider_profiles"}],
            "where": {"fieldFilter": {"field": {"fieldPath": "isListed"}, "op": "EQUAL", "value": {"booleanValue": True}}},
        }
    }


def main():
    alice, bob = sign_up(), sign_up()
    token, bob_token = alice["idToken"], bob["idToken"]
    uid = alice["localId"]
    phone = new_phone()
    path = f"users/{uid}"

    print("Registration")
    for name, change in {
        "admin role is refused": {"role": "admin"},
        "pre-activated account is refused": {"accountStatus": "active"},
        "pre-verified email is refused": {"emailVerified": True},
        "another email address is refused": {"email": "someone@example.com"},
    }.items():
        check(name, register(alice, phone, token, **change), 403)
    check("signed-out write is refused", register(alice, phone, None), 403)
    check("another user's profile is refused", register(alice, phone, bob_token), 403)
    check("a profile without a reserved number is refused", write(path, user_doc(alice, phone), token), 403)
    check("a number without a profile cannot be reserved", write(f"phone_numbers/{phone}", {"userId": uid}, token), 403)
    for bad in ["+92300123456", "+9230012345678", "+924235761234", "+923614567890", "+923000000000", "+923001234567", "03001122334"]:
        check(f"number {bad} is refused", register(alice, bad, token), 403)
    check("a free number can be looked up", read(f"phone_numbers/{phone}", token), 404)
    check("own profile is created", register(alice, phone, token), 200)
    check("own number can be looked up", read(f"phone_numbers/{phone}", token), 200)
    check("a taken number shows as taken", read(f"phone_numbers/{phone}", bob_token), 403)
    check("one number cannot have two accounts", register(bob, phone, bob_token), 403)
    check("others cannot free the number", commit(bob_token, [(f"phone_numbers/{phone}", None)]), 403)
    check("it cannot be freed while in use", commit(token, [(f"phone_numbers/{phone}", None)]), 403)

    print("Privacy")
    check("owner can read own profile", read(path, token), 200)
    check("other users cannot read it", read(path, bob_token), 403)

    print("Verification")
    check("cannot claim email verified", write(path, {"emailVerified": True}, token, ["emailVerified"]), 403)
    check("cannot claim phone verified", write(path, {"phoneVerified": True}, token, ["phoneVerified"]), 403)
    check("cannot activate self", write(path, {"accountStatus": "active"}, token, ["accountStatus"]), 403)
    check("cannot become admin", write(path, {"role": "admin"}, token, ["role"]), 403)
    check("can edit own name", write(path, {"fullName": "New Name"}, token, ["fullName"]), 200)

    token = verify_email(alice, token)
    check("verified email is accepted", write(path, {"emailVerified": True}, token, ["emailVerified"]), 200)
    check("cannot claim a verified phone", write(path, {"phoneVerified": True}, token, ["phoneVerified"]), 403)
    check("the verified email activates the account", write(path, {"accountStatus": "active"}, token, ["accountStatus"]), 200)

    print("Changing the number")
    other = new_phone("333")
    check("a new number must be reserved", write(path, {"phone": other}, token, ["phone"]), 403)
    move = [(path, {"phone": other}, "update"), (f"phone_numbers/{other}", {"userId": uid}), (f"phone_numbers/{phone}", None)]
    check("the number and its reservation move together", commit(token, move), 200)
    check("the old number is free again", read(f"phone_numbers/{phone}", bob_token), 404)
    check("another account can use the old number", register(bob, phone, bob_token), 200)

    print("Provider profile")
    worker = sign_up()
    pid, ptoken = worker["localId"], worker["idToken"]
    pphone = new_phone("301")
    puser, profile = f"users/{pid}", f"provider_profiles/{pid}"
    check("provider account is created", register(worker, pphone, ptoken, role="provider"), 200)
    base = {"userId": pid, "displayName": "RT", "reviewCount": 0, "completedJobsCount": 0, "ratingAggregate": 0, "isListed": False}
    check("fake starting rating is refused", write(profile, {**base, "ratingAggregate": 5}, ptoken), 403)
    check("new provider cannot start listed", write(profile, {**base, "isListed": True}, ptoken), 403)
    check("new profile is created", write(profile, base, ptoken), 200)
    check("own rating cannot be raised", write(profile, {"ratingAggregate": 5}, ptoken, ["ratingAggregate"]), 403)
    check("own display name can change", write(profile, {"displayName": "New"}, ptoken, ["displayName"]), 200)
    check("others cannot edit it", write(profile, {"displayName": "X"}, bob_token, ["displayName"]), 403)
    check("unverified provider cannot list itself", write(profile, {"isListed": True}, ptoken, ["isListed"]), 403)
    check("customers cannot read an unlisted provider", read(profile, bob_token), 403)
    check("active customer cannot list a profile", write(f"provider_profiles/{uid}", {**base, "userId": uid, "isListed": True}, token), 403)

    ptoken = verify_email(worker, ptoken)
    name = f"projects/{PROJECT}/databases/(default)/documents"
    changes = [
        (puser, {"emailVerified": True, "accountStatus": "active"}),
        (profile, {"isListed": True}),
    ]
    writes = [
        {
            "update": {"name": f"{name}/{doc}", "fields": {k: encode(v) for k, v in data.items()}},
            "updateMask": {"fieldPaths": list(data)},
        }
        for doc, data in changes
    ]
    check("verified provider activates and lists in one batch", call("POST", f"{DOCS}:commit", {"writes": writes}, ptoken)[0], 200)
    contact = f"provider_contacts/{pid}"
    check("another number cannot be the contact", write(contact, {"providerId": pid, "phone": phone}, ptoken), 403)
    check("own number is the contact", write(contact, {"providerId": pid, "phone": pphone}, ptoken), 200)
    check("customers can read a listed provider", read(profile, bob_token), 200)
    status, rows = call("POST", f"{DOCS}:runQuery", listed_query(), bob_token)
    check("customers can list providers", (status, any(profile in r.get("document", {}).get("name", "") for r in rows)), (200, True))
    check("signed-out users cannot list providers", call("POST", f"{DOCS}:runQuery", listed_query())[0], 403)
    schedule = f"provider_availability/{pid}"
    check("provider saves own schedule", write(schedule, {"providerId": pid}, ptoken), 200)
    check("others cannot change the schedule", write(schedule, {"providerId": pid}, bob_token), 403)

    print("Favourites")
    favorites = f"favorites/{uid}"
    check("empty own favourites can be read", read(favorites, token), 404)
    check("own favourites are saved", write(favorites, {"customerId": uid}, token), 200)
    check("others cannot read them", read(favorites, bob_token), 403)
    check("others cannot change them", write(favorites, {"customerId": uid}, bob_token), 403)

    print("Google sign-in")
    gmail = f"rt-{uuid.uuid4().hex[:10]}@example.com"
    claims = json.dumps({"sub": uuid.uuid4().hex, "email": gmail, "email_verified": True, "name": "Google User"})
    status, guser = call("POST", f"{IDENTITY}:signInWithIdp?key=demo", {
        "postBody": "providerId=google.com&id_token=" + urllib.parse.quote(claims),
        "requestUri": "http://localhost", "returnSecureToken": True, "returnIdpCredential": True,
    })
    check("Google account signs in", status, 200)
    gtoken, gpath = guser["idToken"], f"users/{guser['localId']}"
    gphone = new_phone("302")
    check("Google user cannot register as admin", register(guser, gphone, gtoken, role="admin"), 403)
    check("Google user registers a profile", register(guser, gphone, gtoken), 200)
    active = {"emailVerified": True, "accountStatus": "active"}
    check("Google email activates the account", write(gpath, active, gtoken, list(active)), 200)
    check("role cannot change later", write(gpath, {"role": "provider"}, gtoken, ["role"]), 403)

    print("Saved addresses")
    address = f"service_addresses/{uuid.uuid4().hex}"
    check("address for someone else is refused", write(address, {"ownerId": uid}, bob_token), 403)
    check("own address is created", write(address, {"ownerId": uid}, token), 200)
    check("others cannot read it", read(address, bob_token), 403)
    query = {
        "structuredQuery": {
            "from": [{"collectionId": "service_addresses"}],
            "where": {"fieldFilter": {"field": {"fieldPath": "ownerId"}, "op": "EQUAL", "value": {"stringValue": uid}}},
        }
    }
    check("owner can list own addresses", call("POST", f"{DOCS}:runQuery", query, token)[0], 200)
    check("others cannot list them", call("POST", f"{DOCS}:runQuery", query, bob_token)[0], 403)

    print("Bookings")
    check("clients cannot write bookings directly", write("bookings/b1", {"customerId": uid}, token), 403)

    print(f"\n{'ALL PASSED' if failures == 0 else f'{failures} FAILED'}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
