"""Admin and device-token rules checks against the LOCAL Firebase emulators.

Start the emulators first (see accounts_emulator_test.py), then run:
  python tests/admin_emulator_test.py
"""

import sys
import uuid

import accounts_emulator_test as base
from accounts_emulator_test import DOCS, call, check, read, sign_up
from bookings_emulator_test import Person, commit, delete, now, patch, put, query


def new_admin():
    account = sign_up()
    # "owner" is the emulator's stand-in for the Firebase console.
    status = call("PATCH", f"{DOCS}/admins/{account['localId']}", {"fields": {"name": {"stringValue": "Test Admin"}}}, "owner")[0]
    assert status == 200
    return account["localId"], account["idToken"]


def seed(path, data):
    assert call("POST", f"{DOCS}:commit", {"writes": [put(path, data)]}, "owner")[0] == 200


def main():
    uid, admin = new_admin()
    c, p = Person("customer", "303", "Sana Admin Test"), Person("provider", "304", "Ali Admin Test")

    def log(entity_type, entity_id, **changes):
        lid = f"log-{uuid.uuid4()}"
        return lid, put(f"admin_audit_logs/{lid}", {
            "id": lid, "adminId": uid, "adminName": "Test Admin", "action": "TEST", "entityType": entity_type,
            "entityId": entity_id, "reason": "Rules test", "beforeAfter": "a -> b", "createdAt": now(), **changes})

    def act(entity_type, entity_id, path, data, *more, token=admin, new=False, **log_changes):
        lid, entry = log(entity_type, entity_id, **log_changes)
        write = put if new else patch
        return commit(token, write(path, {**data, "lastAuditId": lid}), entry, *(patch(m, {**d, "lastAuditId": lid}) for m, d in more))

    print("Who is an admin")
    check("a user cannot make themselves admin", commit(c.token, put(f"admins/{c.id}", {"name": "X"})), 403)
    check("an admin cannot add another admin", commit(admin, put(f"admins/{c.id}", {"name": "X"})), 403)
    check("an admin can read the own entry", read(f"admins/{uid}", admin), 200)
    check("others cannot read it", read(f"admins/{uid}", c.token), 403)

    print("Reading")
    for name in ("users", "bookings", "payments", "complaints_disputes", "no_show_reports", "admin_audit_logs", "provider_profiles"):
        body = {"structuredQuery": {"from": [{"collectionId": name}], "limit": 500}}
        check(f"admin lists {name}", call("POST", f"{DOCS}:runQuery", body, admin)[0], 200)
        check(f"customers cannot list all {name}", call("POST", f"{DOCS}:runQuery", body, c.token)[0], 403)

    print("Account status")
    user, profile = f"users/{p.id}", f"provider_profiles/{p.id}"
    suspended = {"accountStatus": "suspended"}
    check("a change without a log is refused", commit(admin, patch(user, suspended)), 403)
    check("a log about someone else is refused", act("user", c.id, user, suspended), 403)
    check("a log in another name is refused", act("user", p.id, user, suspended, adminId=c.id), 403)
    check("customers cannot suspend", act("user", p.id, user, suspended, token=c.token, adminId=c.id), 403)
    check("suspended providers cannot stay listed", act("user", p.id, user, suspended, (profile, {"isListed": True})), 403)
    check("admin suspends and hides a provider", act("user", p.id, user, suspended, (profile, {"isListed": False})), 200)
    check("the provider cannot undo it", commit(p.token, patch(user, {"accountStatus": "active"})), 403)
    check("the provider cannot list again", commit(p.token, patch(profile, {"isListed": True})), 403)
    check("admin reactivates and lists", act("user", p.id, user, {"accountStatus": "active"}, (profile, {"isListed": True})), 200)
    check("admin cannot change a role", act("user", c.id, f"users/{c.id}", {"role": "provider"}), 403)
    check("admin cannot change a rating", act("user", p.id, profile, {"ratingAggregate": 5}), 403)
    fresh = sign_up()
    assert base.register(fresh, base.new_phone("305"), fresh["idToken"]) == 200
    check("unverified accounts cannot be activated", act("user", fresh["localId"], f"users/{fresh['localId']}", {"accountStatus": "active"}), 403)
    old_log, entry = log("user", c.id)
    assert commit(admin, entry) == 200
    check("an old log cannot be reused", commit(admin, patch(f"users/{c.id}", {**suspended, "lastAuditId": old_log})), 403)

    print("Disputes and no-shows")
    did, rid = f"dsp-{uuid.uuid4()}", f"ns-{uuid.uuid4()}"
    seed(f"complaints_disputes/{did}", {"id": did, "reporterId": c.id, "status": "open", "adminResolution": None})
    seed(f"no_show_reports/{rid}", {"id": rid, "reporterId": c.id, "reportedUserId": p.id, "reviewStatus": "submitted", "adminFinding": None, "warningIssuedAt": None})
    check("admin resolves a dispute", act("dispute", did, f"complaints_disputes/{did}", {"status": "resolved", "adminResolution": "Done", "resolvedAt": now()}), 200)
    check("admin cannot rewrite the complaint", act("dispute", did, f"complaints_disputes/{did}", {"description": "Other"}), 403)
    report, finding = f"no_show_reports/{rid}", {"reviewStatus": "confirmed", "adminFinding": "Confirmed", "warningIssuedAt": now()}
    warn = {"warningCount": 1}
    check("no warning without a finding", act("no_show_report", rid, user, warn), 403)
    check("no warning for the reporter", act("no_show_report", rid, report, finding, (f"users/{c.id}", warn)), 403)
    check("only one warning per report", act("no_show_report", rid, report, finding, (user, {"warningCount": 2})), 403)
    check("a confirmed no-show adds one warning", act("no_show_report", rid, report, finding, (user, warn)), 200)
    check("the same report cannot warn twice", act("no_show_report", rid, report, {**finding, "warningIssuedAt": now(hours=1)}, (user, {"warningCount": 2})), 403)

    print("Categories, settings and logs")
    category = {"id": "plumber", "name": "Plumber", "description": "Leaks", "active": False}
    check("admin pauses a category", act("service_category", "plumber", "service_categories/plumber", category, new=True), 200)
    check("a fifth category is refused", act("service_category", "painter", "service_categories/painter", {**category, "id": "painter"}, new=True), 403)
    check("customers cannot change categories", commit(c.token, put("service_categories/plumber", category)), 403)
    check("admin restores the category", act("service_category", "plumber", "service_categories/plumber", {"active": True}), 200)
    check("admin saves the policy", act("settings", "system_policy", "system_settings/policy", {"cancellationCutoffHours": 2}, new=True), 200)
    check("customers read the policy", read("system_settings/policy", c.token), 200)
    check("customers cannot change it", commit(c.token, put("system_settings/policy", {"cancellationCutoffHours": 0})), 403)
    check("logs cannot be changed", commit(admin, patch(f"admin_audit_logs/{old_log}", {"reason": "Changed later"})), 403)
    check("logs cannot be deleted", commit(admin, delete(f"admin_audit_logs/{old_log}")), 403)

    print("Notifications")
    def notice(**changes):
        nid = f"notif-{uuid.uuid4()}"
        return put(f"notifications/{nid}", {"id": nid, "userId": c.id, "type": "accountStatusChanged", "title": "T", "body": "B",
                                            "relatedEntityId": c.id, "readAt": None, "createdAt": now(), **changes})
    check("admin informs a user", commit(admin, notice()), 200)
    check("users cannot fake it", commit(p.token, notice()), 403)
    check("admin cannot fake booking steps", commit(admin, notice(type="bookingConfirmed")), 403)
    check("the user reads it", query(c.token, "notifications", "userId", "EQUAL", c.id), (200, 1))
    token = f"device_tokens/{uuid.uuid4().hex}"
    mine = {"userId": c.id, "platform": "android", "updatedAt": now()}
    check("a phone is registered", commit(c.token, put(token, mine)), 200)
    check("not for someone else", commit(p.token, put(f"device_tokens/{uuid.uuid4().hex}", mine)), 403)
    check("nobody can read tokens", (read(token, c.token), read(token, admin)), (403, 403))
    check("the next account takes over the phone", commit(p.token, put(token, {**mine, "userId": p.id})), 200)
    check("the old account cannot remove it", commit(c.token, delete(token)), 403)
    check("the owner removes it", commit(p.token, delete(token)), 200)

    print(f"\n{'ALL PASSED' if base.failures == 0 else f'{base.failures} FAILED'}")
    return 1 if base.failures else 0


if __name__ == "__main__":
    sys.exit(main())
