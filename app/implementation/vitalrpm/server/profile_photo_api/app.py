"""
SmartHealth VPS API: profile photos + doctor medical file uploads.

Profile photo:
  POST /api/upload-profile-photo  (multipart field: file)

Medical folder (doctor only, patient must be linked via usermaster.doctor):
  POST /api/medical-files  (multipart file + form: patient_firestore_doc_id, patient_query_id,
    optional visible_to_patient: true/false)
Emergency health alert (patient or linked doctor, Firebase Bearer token):
  POST /api/emergency-health-alert  (JSON: patientAuthUid, to, subject, patientName,
  optional patientEmail, optional patientAge, issueTitle, issueDetail, resolution)

  SMTP env (required to send mail): SMTP_HOST, SMTP_PORT (default 587), SMTP_USER, SMTP_PASSWORD,
  SMTP_FROM, SMTP_USE_TLS (default true). For port 465 set SMTP_USE_TLS=false and SMTP_SSL=true.

Environment:
  GOOGLE_APPLICATION_CREDENTIALS, PUBLIC_BASE, UPLOAD_DIR, MEDICAL_UPLOAD_DIR, MAX_UPLOAD_MB
"""

from __future__ import annotations

import os
import re
import smtplib
import ssl
import uuid
from email.mime.text import MIMEText
from datetime import datetime, timezone
from urllib.parse import quote
from typing import Optional

import firebase_admin
from firebase_admin import auth, credentials, firestore
from flask import Flask, jsonify, request, send_from_directory
from werkzeug.exceptions import RequestEntityTooLarge
from werkzeug.utils import secure_filename

app = Flask(__name__)

_max_mb = int(os.environ.get("MAX_UPLOAD_MB", "25"))
app.config["MAX_CONTENT_LENGTH"] = max(1, _max_mb) * 1024 * 1024

_cred_path = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
if not _cred_path or not os.path.isfile(_cred_path):
    raise RuntimeError(
        "Set GOOGLE_APPLICATION_CREDENTIALS to your Firebase service account JSON path."
    )

firebase_admin.initialize_app(credentials.Certificate(_cred_path))

PUBLIC_BASE = os.environ.get("PUBLIC_BASE", "https://localhost").rstrip("/")
UPLOAD_DIR = os.environ.get("UPLOAD_DIR", "/var/www/profile_uploads")
MEDICAL_UPLOAD_DIR = os.environ.get("MEDICAL_UPLOAD_DIR", "/var/www/medical_uploads")
os.makedirs(UPLOAD_DIR, mode=0o775, exist_ok=True)
os.makedirs(MEDICAL_UPLOAD_DIR, mode=0o775, exist_ok=True)

_db = firestore.client()

# Firestore doc IDs are UTF-8; reject only path traversal / separators.
_FIRESTORE_DOC_ID_MAX = 1500


def _safe_patient_fs_id(s: str) -> bool:
    if not isinstance(s, str) or not s:
        return False
    if len(s) > _FIRESTORE_DOC_ID_MAX:
        return False
    if ".." in s or "/" in s or "\\" in s or "\x00" in s:
        return False
    return True


def _medical_download_name(storage_file_name: str) -> str:
    """Strip leading uuid_ prefix from stored names for friendlier downloads."""
    parts = storage_file_name.split("_", 1)
    if (
        len(parts) == 2
        and len(parts[0]) == 32
        and all(c in "0123456789abcdef" for c in parts[0].lower())
    ):
        return parts[1] or storage_file_name
    return storage_file_name


def _medical_file_public_url(patient_fs_id: str, storage_file_name: str) -> str:
    seg_p = quote(patient_fs_id, safe="")
    seg_f = quote(storage_file_name, safe="")
    return f"{PUBLIC_BASE}/uploads/medical/{seg_p}/{seg_f}"


@app.errorhandler(RequestEntityTooLarge)
def _too_large(_e):
    return jsonify({"error": "file_too_large"}), 413


def _bearer_uid() -> str | None:
    auth_header = request.headers.get("Authorization", "")
    if not auth_header.startswith("Bearer "):
        return None
    token = auth_header[7:].strip()
    if not token:
        return None
    try:
        decoded = auth.verify_id_token(token)
        return str(decoded["uid"])
    except Exception:
        return None


def _doctor_for_uid(uid: str) -> dict | None:
    for doc in _db.collection("usermaster").where("userId", "==", uid).limit(1).stream():
        d = doc.to_dict() or {}
        if str(d.get("usertype", "")).strip().lower() == "doctor":
            return d
    return None


def _verify_doctor_patient(doctor_public_id: str, patient_firestore_id: str) -> bool:
    pref = _db.collection("usermaster").document(patient_firestore_id).get()
    if not pref.exists:
        return False
    p = pref.to_dict() or {}
    doc_doctor = str(p.get("doctor", "")).strip()
    want = str(doctor_public_id).strip()
    return bool(want) and doc_doctor == want and doc_doctor not in ("N/A", "")


def _visible_to_patient_from_form(val: Optional[str]) -> bool:
    if val is None or not str(val).strip():
        return True
    s = str(val).strip().lower()
    return s not in ("0", "false", "no", "hidden", "off")


@app.get("/api/health")
def health():
    return jsonify({"ok": True})


def _user_by_uid(uid: str) -> dict | None:
    if not uid:
        return None
    for doc in _db.collection("usermaster").where("userId", "==", uid).limit(1).stream():
        return doc.to_dict() or {}
    return None


def _can_send_emergency_alert(caller_uid: str, patient_uid: str, to_email: str) -> bool:
    """Caller must be the patient, or their linked doctor; `to` must match patient emergency email."""
    to_norm = (to_email or "").strip().lower()
    if not caller_uid or not patient_uid or not to_norm:
        return False
    patient = _user_by_uid(patient_uid)
    if not patient:
        return False
    if str(patient.get("usertype", "")).strip().lower() != "patient":
        return False
    em = str(patient.get("emergencyContactEmail", "")).strip().lower()
    if not em or em != to_norm:
        return False
    if caller_uid == patient_uid:
        return True
    caller = _user_by_uid(caller_uid)
    if not caller:
        return False
    if str(caller.get("usertype", "")).strip().lower() != "doctor":
        return False
    doc_pub = str(caller.get("doctorId", "")).strip()
    if not doc_pub or doc_pub == "N/A":
        return False
    pat_doctor = str(patient.get("doctor", "")).strip()
    return bool(pat_doctor) and pat_doctor == doc_pub


def _send_email_smtp(to_addr: str, subject: str, body: str) -> None:
    host = os.environ.get("SMTP_HOST", "").strip()
    if not host:
        raise RuntimeError("SMTP_HOST is not set")

    port = int(os.environ.get("SMTP_PORT", "587"))
    user = os.environ.get("SMTP_USER", "").strip()
    password = os.environ.get("SMTP_PASSWORD", "")
    from_addr = os.environ.get("SMTP_FROM", user).strip()
    if not from_addr:
        raise RuntimeError("SMTP_FROM or SMTP_USER must be set")

    use_tls = os.environ.get("SMTP_USE_TLS", "true").lower() in ("1", "true", "yes")
    use_ssl = os.environ.get("SMTP_SSL", "false").lower() in ("1", "true", "yes")

    msg = MIMEText(body, "plain", "utf-8")
    msg["Subject"] = subject
    msg["From"] = from_addr
    msg["To"] = to_addr

    if use_ssl:
        context = ssl.create_default_context()
        with smtplib.SMTP_SSL(host, port, context=context) as server:
            if user:
                server.login(user, password)
            server.sendmail(from_addr, [to_addr], msg.as_string())
        return

    with smtplib.SMTP(host, port) as server:
        if use_tls:
            context = ssl.create_default_context()
            server.starttls(context=context)
        if user:
            server.login(user, password)
        server.sendmail(from_addr, [to_addr], msg.as_string())


@app.post("/api/emergency-health-alert")
def emergency_health_alert():
    """
    JSON body: patientAuthUid, to, subject, patientName, patientEmail (optional),
    patientAge (optional), issueTitle, issueDetail, resolution
    """
    uid = _bearer_uid()
    if uid is None:
        return jsonify({"error": "invalid_token"}), 401

    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify({"error": "expected_json"}), 400

    patient_uid = str(data.get("patientAuthUid", "")).strip()
    to_addr = str(data.get("to", "")).strip()
    subject = str(data.get("subject", "")).strip() or "Health alert"
    patient_name = str(data.get("patientName", "")).strip() or "Patient"
    patient_account_email = str(data.get("patientEmail", "")).strip()
    patient_age = data.get("patientAge")
    issue_title = str(data.get("issueTitle", "")).strip()
    issue_detail = str(data.get("issueDetail", "")).strip()
    resolution = str(data.get("resolution", "")).strip()

    if not patient_uid or not to_addr:
        return jsonify({"error": "missing_patient_or_to"}), 400

    if not _can_send_emergency_alert(uid, patient_uid, to_addr):
        return jsonify({"error": "forbidden"}), 403

    # Light sanity check on email shape
    if not re.match(r"^[\w.\-+]+@[\w.-]+\.[a-z]{2,}$", to_addr, re.I):
        return jsonify({"error": "invalid_to"}), 400

    age_line = ""
    if patient_age is not None:
        try:
            age_line = f"Age: {int(patient_age)}\n"
        except (TypeError, ValueError):
            age_line = f"Age: {patient_age}\n"
    email_line = (
        f"Patient account email: {patient_account_email}\n"
        if patient_account_email
        else ""
    )

    body = (
        f"Health alert — SmartHealth\n\n"
        f"Patient: {patient_name}\n"
        f"{age_line}"
        f"{email_line}"
        f"Resolution: {resolution}\n\n"
        f"Issue: {issue_title}\n\n"
        f"Clinical summary:\n{issue_detail}\n"
    )

    try:
        _send_email_smtp(to_addr, subject, body)
    except RuntimeError as e:
        return jsonify({"error": "smtp_config", "detail": str(e)}), 503
    except smtplib.SMTPException as e:
        # Auth failures, relay denied, Gmail 535, etc.
        return jsonify({"error": "smtp_send_failed", "detail": str(e)}), 502
    except OSError as e:
        return jsonify({"error": "smtp_send_failed", "detail": str(e)}), 502

    return jsonify({"ok": True})


@app.get("/uploads/<name>")
def serve_upload(name):
    safe = os.path.basename(name)
    if not safe or safe != name or safe.startswith("."):
        return jsonify({"error": "bad_path"}), 400
    return send_from_directory(UPLOAD_DIR, safe, max_age=86400)


@app.get("/uploads/medical/<patient_id>/<filename>")
def serve_medical(patient_id, filename):
    if not _safe_patient_fs_id(patient_id or ""):
        return jsonify({"error": "bad_path"}), 400
    safe_f = os.path.basename(filename)
    if not safe_f or safe_f != filename or safe_f.startswith("."):
        return jsonify({"error": "bad_path"}), 400
    sub = os.path.join(MEDICAL_UPLOAD_DIR, patient_id)
    if not os.path.isdir(sub):
        return jsonify({"error": "not_found"}), 404
    return send_from_directory(
        sub,
        safe_f,
        max_age=86400,
        as_attachment=True,
        download_name=_medical_download_name(safe_f),
    )


@app.post("/api/upload-profile-photo")
def upload_profile_photo():
    uid = _bearer_uid()
    if uid is None:
        return jsonify({"error": "invalid_token"}), 401

    if "file" not in request.files:
        return jsonify({"error": "no_file_field"}), 400
    f = request.files["file"]
    if f is None or not f.filename:
        return jsonify({"error": "empty_file"}), 400

    name = f"{uid}_{uuid.uuid4().hex}.jpg"
    path = os.path.join(UPLOAD_DIR, name)
    f.save(path)
    url = f"{PUBLIC_BASE}/uploads/{name}"
    return jsonify({"url": url})


@app.post("/api/medical-files")
def upload_medical_file():
    uid = _bearer_uid()
    if uid is None:
        return jsonify({"error": "invalid_token"}), 401

    doctor = _doctor_for_uid(uid)
    if not doctor:
        return jsonify({"error": "not_doctor"}), 403
    doctor_pub = str(doctor.get("doctorId", "")).strip()
    if not doctor_pub or doctor_pub == "N/A":
        return jsonify({"error": "doctor_id_missing"}), 403

    patient_fs_id = request.form.get("patient_firestore_doc_id", "").strip()
    patient_qid = request.form.get("patient_query_id", "").strip()
    if not patient_fs_id or not patient_qid:
        return jsonify({"error": "missing_patient_ids"}), 400
    if not _safe_patient_fs_id(patient_fs_id):
        return jsonify({"error": "invalid_patient_firestore_id"}), 400

    if not _verify_doctor_patient(doctor_pub, patient_fs_id):
        return jsonify({"error": "forbidden_patient"}), 403

    f = request.files.get("file")
    if f is None or not f.filename:
        return jsonify({"error": "empty_file"}), 400

    orig = secure_filename(f.filename) or "file"
    unique = f"{uuid.uuid4().hex}_{orig}"
    subdir = os.path.join(MEDICAL_UPLOAD_DIR, patient_fs_id)
    os.makedirs(subdir, mode=0o775, exist_ok=True)
    path = os.path.join(subdir, unique)
    f.save(path)

    url = _medical_file_public_url(patient_fs_id, unique)
    display = request.form.get("display_name", "").strip() or orig
    visible_patient = _visible_to_patient_from_form(
        request.form.get("visible_to_patient"),
    )

    ref = _db.collection("patient_medical_files").document()
    ref.set(
        {
            "patientId": patient_qid,
            "patientFirestoreDocId": patient_fs_id,
            "uploadedByUserId": uid,
            "originalFileName": display,
            "storageFileName": unique,
            "url": url,
            "visibleToPatient": visible_patient,
            "createdAt": datetime.now(timezone.utc),
        }
    )

    return jsonify({"url": url, "id": ref.id})


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)
