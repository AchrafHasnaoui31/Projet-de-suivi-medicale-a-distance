#!/usr/bin/env python3
"""
Set Firebase Auth custom claim required by firestore.rules for doctors reading
health_issue_approvals:

  doctorPublicId == usermaster field doctorId for that doctor account.

Usage (once per doctor account, after deploy):
  pip install firebase-admin
  export GOOGLE_APPLICATION_CREDENTIALS=/path/to/serviceAccount.json
  python3 tools/set_doctor_claim.py --uid DOCTOR_AUTH_UID --doctor-public-id UUID_FROM_USERMASTER

Find DOCTOR_AUTH_UID: Firebase Console → Authentication → Users.
Find UUID: Firestore usermaster → doctor document → field doctorId (same as patient.doctor).

After running, the doctor must fully sign out and sign in again (or wait for token
refresh) so the ID token includes the new claim.
"""

from __future__ import annotations

import argparse
import os
import sys


def main() -> int:
    p = argparse.ArgumentParser(description="Set doctorPublicId custom claim for SmartHealth doctors.")
    p.add_argument("--uid", required=True, help="Firebase Auth UID of the doctor user")
    p.add_argument(
        "--doctor-public-id",
        required=True,
        help="Value of usermaster.doctorId for this doctor (public id linked to patients)",
    )
    args = p.parse_args()

    cred = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
    if not cred or not os.path.isfile(cred):
        print(
            "Set GOOGLE_APPLICATION_CREDENTIALS to a Firebase service account JSON "
            "with Firebase Authentication Admin permissions.",
            file=sys.stderr,
        )
        return 1

    import firebase_admin  # type: ignore
    from firebase_admin import auth, credentials  # type: ignore

    firebase_admin.initialize_app(credentials.Certificate(cred))

    uid = args.uid.strip()
    did = args.doctor_public_id.strip()
    if not uid or not did:
        print("uid and doctor-public-id must be non-empty", file=sys.stderr)
        return 1

    auth.set_custom_user_claims(uid, {"doctorPublicId": did})
    print(f"OK: user {uid} now has custom claim doctorPublicId={did}")
    print("Ask the doctor to sign out and sign in again in the app.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
