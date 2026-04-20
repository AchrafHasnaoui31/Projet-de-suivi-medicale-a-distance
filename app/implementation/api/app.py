import uuid
from datetime import datetime, timezone
from urllib.parse import quote

from flask import Flask, jsonify, request, send_from_directory
from werkzeug.exceptions import RequestEntityTooLarge
from werkzeug.utils import secure_filename
from sklearn.preprocessing import MinMaxScaler
from sklearn.ensemble import IsolationForest
import numpy as np
import xgboost as xgb
import pickle
import json
import os
import re
import smtplib
import ssl
from email.mime.text import MIMEText
from typing import Any, Dict, List, Optional, Tuple
from google.cloud import storage
from google.oauth2 import service_account

# Firebase Admin + Firestore (lazy) for POST /api/emergency-health-alert only
_firebase_admin_ready = False
_firestore_db = None

# Defining the flask app
app = Flask(__name__)

_max_upload_mb = int(os.environ.get("MAX_UPLOAD_MB", "25"))
app.config["MAX_CONTENT_LENGTH"] = max(1, _max_upload_mb) * 1024 * 1024

PUBLIC_BASE = os.environ.get("PUBLIC_BASE", "https://localhost").rstrip("/")
UPLOAD_DIR = os.environ.get("UPLOAD_DIR", "/var/www/profile_uploads")
MEDICAL_UPLOAD_DIR = os.environ.get("MEDICAL_UPLOAD_DIR", "/var/www/medical_uploads")
try:
    os.makedirs(UPLOAD_DIR, mode=0o775, exist_ok=True)
    os.makedirs(MEDICAL_UPLOAD_DIR, mode=0o775, exist_ok=True)
except OSError:
    pass

_FIRESTORE_DOC_ID_MAX = 1500

_storage_client: Optional[storage.Client] = None


def _get_storage_client() -> storage.Client:
    """
    Lazy GCS client. Prefer GOOGLE_APPLICATION_CREDENTIALS (set in systemd on VPS),
    else key.json next to this file (local dev).
    """
    global _storage_client
    if _storage_client is not None:
        return _storage_client

    creds_path = os.environ.get('GOOGLE_APPLICATION_CREDENTIALS', '').strip()
    key_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'key.json')

    if creds_path and os.path.isfile(creds_path):
        with open(creds_path, 'r', encoding='utf-8') as f:
            info = json.load(f)
        project = info.get('project_id', '').strip()
        credentials = service_account.Credentials.from_service_account_info(info)
        _storage_client = storage.Client(project=project or None, credentials=credentials)
    elif os.path.isfile(key_path):
        with open(key_path, 'r', encoding='utf-8') as f:
            key_creds = json.load(f)
        credentials = service_account.Credentials.from_service_account_info(key_creds)
        _storage_client = storage.Client(
            project=key_creds.get('project_id'),
            credentials=credentials,
        )
    else:
        raise FileNotFoundError(
            'GCS credentials missing: set GOOGLE_APPLICATION_CREDENTIALS to a JSON key '
            f'or place key.json at {key_path}',
        )

    return _storage_client


def _ensure_firebase_admin() -> None:
    global _firebase_admin_ready
    if _firebase_admin_ready:
        return
    import firebase_admin
    from firebase_admin import credentials

    cred_path = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
    if not cred_path or not os.path.isfile(cred_path):
        raise RuntimeError(
            "Set GOOGLE_APPLICATION_CREDENTIALS to your Firebase Admin / service account JSON."
        )
    if not firebase_admin._apps:
        firebase_admin.initialize_app(credentials.Certificate(cred_path))
    _firebase_admin_ready = True


def _firebase_firestore():
    """Lazily init Firestore using GOOGLE_APPLICATION_CREDENTIALS (same JSON as GCS)."""
    global _firestore_db
    _ensure_firebase_admin()
    if _firestore_db is not None:
        return _firestore_db
    from firebase_admin import firestore as fb_firestore

    _firestore_db = fb_firestore.client()
    return _firestore_db


def _bearer_uid() -> Optional[str]:
    """Firebase ID token from Authorization: Bearer … (shared by emergency + uploads)."""
    from firebase_admin import auth

    auth_header = request.headers.get("Authorization", "")
    if not auth_header.startswith("Bearer "):
        return None
    token = auth_header[7:].strip()
    if not token:
        return None
    try:
        _ensure_firebase_admin()
        decoded = auth.verify_id_token(token)
        return str(decoded["uid"])
    except Exception:
        return None


def _safe_patient_fs_id(s: str) -> bool:
    if not isinstance(s, str) or not s:
        return False
    if len(s) > _FIRESTORE_DOC_ID_MAX:
        return False
    if ".." in s or "/" in s or "\\" in s or "\x00" in s:
        return False
    return True


def _medical_download_name(storage_file_name: str) -> str:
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


def _doctor_for_uid(uid: str) -> Optional[Dict[str, Any]]:
    if not uid:
        return None
    db = _firebase_firestore()
    for doc in db.collection("usermaster").where("userId", "==", uid).limit(1).stream():
        d = doc.to_dict() or {}
        if str(d.get("usertype", "")).strip().lower() == "doctor":
            return d
    return None


def _verify_doctor_patient(doctor_public_id: str, patient_firestore_id: str) -> bool:
    db = _firebase_firestore()
    pref = db.collection("usermaster").document(patient_firestore_id).get()
    if not pref.exists:
        return False
    p = pref.to_dict() or {}
    doc_doctor = str(p.get("doctor", "")).strip()
    want = str(doctor_public_id).strip()
    return bool(want) and doc_doctor == want and doc_doctor not in ("N/A", "")


def _visible_to_patient_from_form(val: Optional[str]) -> bool:
    """Multipart field `visible_to_patient`; default True (legacy uploads)."""
    if val is None or not str(val).strip():
        return True
    s = str(val).strip().lower()
    return s not in ("0", "false", "no", "hidden", "off")


def _user_by_uid_firestore(uid: str) -> Optional[Dict[str, Any]]:
    if not uid:
        return None
    db = _firebase_firestore()
    for doc in db.collection("usermaster").where("userId", "==", uid).limit(1).stream():
        return doc.to_dict() or {}
    return None


def _can_send_emergency_alert(caller_uid: str, patient_uid: str, to_email: str) -> bool:
    to_norm = (to_email or "").strip().lower()
    if not caller_uid or not patient_uid or not to_norm:
        return False
    patient = _user_by_uid_firestore(patient_uid)
    if not patient:
        return False
    if str(patient.get("usertype", "")).strip().lower() != "patient":
        return False
    em = str(patient.get("emergencyContactEmail", "")).strip().lower()
    if not em or em != to_norm:
        return False
    if caller_uid == patient_uid:
        return True
    caller = _user_by_uid_firestore(caller_uid)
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


@app.errorhandler(RequestEntityTooLarge)
def _upload_too_large(_e):
    return jsonify({"error": "file_too_large"}), 413


@app.route("/uploads/<name>")
def serve_profile_upload(name):
    safe = os.path.basename(name)
    if not safe or safe != name or safe.startswith("."):
        return jsonify({"error": "bad_path"}), 400
    return send_from_directory(UPLOAD_DIR, safe, max_age=86400)


@app.route("/uploads/medical/<patient_id>/<filename>")
def serve_medical_upload(patient_id, filename):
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


@app.route("/api/upload-profile-photo", methods=["POST"])
def upload_profile_photo():
    """Multipart field `file`; Bearer token required. JSON: {\"url\": \"...\"}."""
    uid = _bearer_uid()
    if uid is None:
        return jsonify({"error": "invalid_token"}), 401

    if "file" not in request.files:
        return jsonify({"error": "no_file_field"}), 400
    f = request.files["file"]
    if f is None or not f.filename:
        return jsonify({"error": "empty_file"}), 400

    fname = f"{uid}_{uuid.uuid4().hex}.jpg"
    path = os.path.join(UPLOAD_DIR, fname)
    f.save(path)
    url = f"{PUBLIC_BASE}/uploads/{fname}"
    return jsonify({"url": url})


@app.route("/api/medical-files", methods=["POST"])
def upload_medical_file():
    """Doctor only; multipart `file` + patient_firestore_doc_id, patient_query_id."""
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

    db = _firebase_firestore()
    ref = db.collection("patient_medical_files").document()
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


@app.route("/api/emergency-health-alert", methods=["POST"])
def emergency_health_alert():
    """Same contract as vitalrpm/server/profile_photo_api — SMTP via env; Firestore authz."""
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

    email_body = (
        f"Health alert — SmartHealth\n\n"
        f"Patient: {patient_name}\n"
        f"{age_line}"
        f"{email_line}"
        f"Resolution: {resolution}\n\n"
        f"Issue: {issue_title}\n\n"
        f"Clinical summary:\n{issue_detail}\n"
    )

    try:
        _send_email_smtp(to_addr, subject, email_body)
    except RuntimeError as e:
        return jsonify({"error": "smtp_config", "detail": str(e)}), 503
    except smtplib.SMTPException as e:
        return jsonify({"error": "smtp_send_failed", "detail": str(e)}), 502
    except OSError as e:
        return jsonify({"error": "smtp_send_failed", "detail": str(e)}), 502

    return jsonify({"ok": True})


@app.route('/forecast', methods=['POST'])
def forecast_predict():
    # Get the request data
    data = request.get_json()

    array_data = np.array(data['vitals'])  # Convert the data to a numpy array

    # Reshape the input data if it's a 1D array
    if array_data.ndim == 1:
        array_data = array_data.reshape(1, -1)

    input_data = np.array(array_data)  # Convert the data to a numpy array

    with open('pickle/forecast_scaler.pkl', 'rb') as file:
        forecast_scaler = pickle.load(file)
    print('Loaded Forecast Scaler')

    normalized_data = forecast_scaler.transform(input_data)
    
    data = xgb.DMatrix(normalized_data) # Converting the numpy array to a DMatrix object

    print('Begin Prediction')
    forecast_model = xgb.Booster()
    forecast_model.load_model('xgb_forecasting.json')
    print('Loaded Forecast Model')

    forecast = forecast_model.predict(data) # Forecasting each row of the data
    forecast = forecast_scaler.inverse_transform(forecast)

    # Get the last value of your predictions array as the next day's value
    np_array = forecast[-1]
    print("Forecasted Vitals: ", np_array)

    # convert to a nested Python list
    nested_list = np.squeeze(np_array).tolist()
    
    rounded_list = [round(num, 2) for num in nested_list]
    print("Forecasted Vitals: ", rounded_list)

    status_response = get_status({'vitals': rounded_list})
    status = status_response['status']
    print("Patient Health Status: ", status)

    del forecast_model, forecast, status_response, normalized_data, array_data, input_data, data, nested_list, np_array

    # # Return the status and forecast as a JSON response
    response = {'forecasted_vitals': rounded_list, 'status': status}

    return jsonify(response)


@app.route('/status', methods=['POST'])
def status_predict():
    # Get the request data
    data = request.get_json()
    response = get_status(data)
    return jsonify(response)
    
def get_status(data):

    input_data = np.array(data['vitals'])  # Convert the data to a numpy array

    # Reshape the input data if it's a 1D array
    if input_data.ndim == 1:
        input_data = input_data.reshape(1, -1)

    with open('pickle/status_scaler.pkl', 'rb') as file:
        status_min_value, status_max_value = pickle.load(file)
    print('Loaded Status Scaler')

    normalized_input = (input_data - status_min_value) / (status_max_value - status_min_value)

    bucket = _get_storage_client().bucket('vitalrpm-models')
    blob = bucket.blob('hybridmodel.pkl')
    file_contents = blob.download_as_string()

    #Hybrid Health Status Model & Scaler
    status_model = pickle.loads(file_contents)
    print('Loaded Status Model')

    # Pass the scaled data to your model for inference
    acuity = status_model.predict(normalized_input)
    print("Patient Health Status Classification: ", acuity)

    # Map the prediction to a text status
    status = get_status_type(acuity)
    print("Patient Health Status: ", status)

    del status_model, bucket, blob, status_min_value, input_data, status_max_value, file_contents, normalized_input

    # Return the status as a JSON response
    response = {'status': status[0], 'vitals': data['vitals'], 'predicted_acuity': str(acuity[0])}
    return response

def get_status_type(prediction):
    print('Getting Patient Status')
    # Define a dictionary mapping each prediction value to a text status
    status_map = {
        1: 'status_critical',
        2: 'status_high',
        3: 'status_warning',
        4: 'status_normal',
        5: 'status_normal'
    }

    # Check if the prediction is a scalar value or an array of values
    if isinstance(prediction, (int, float)):
        return status_map[prediction]
    else:
        return [status_map[p] for p in prediction]


_ANOMALY_METRIC_CONFIG = {
    'heart_rate': {
        'warning_low': 50,
        'warning_high': 100,
        'critical_low': 40,
        'critical_high': 130,
        'label': 'Heart Rate',
        'unit': 'bpm',
    },
    'spo2': {
        'warning_low': 95,
        'critical_low': 90,
        'label': 'SpO2',
        'unit': '%',
    },
    'temperature_c': {
        'warning_high': 37.5,
        'critical_high': 38.5,
        'label': 'Temperature',
        'unit': 'C',
    },
    'breathing_rate': {
        'warning_low': 12,
        'warning_high': 20,
        'critical_low': 8,
        'critical_high': 25,
        'label': 'Breathing Rate',
        'unit': 'br/min',
    },
}


def _safe_float(v: Any) -> Optional[float]:
    try:
        if v is None:
            return None
        return float(v)
    except (TypeError, ValueError):
        return None


def _values_from_history(history: List[Dict[str, Any]], key: str) -> List[float]:
    vals: List[float] = []
    for row in history:
        val = _safe_float(row.get(key))
        if val is not None:
            vals.append(val)
    return vals


def _robust_stats(values: List[float]) -> Tuple[Optional[float], Optional[float]]:
    if not values:
        return None, None
    arr = np.array(values, dtype=float)
    med = float(np.median(arr))
    mad = float(np.median(np.abs(arr - med)))
    return med, mad


def _zscore_from_baseline(latest: float, values: List[float]) -> float:
    if len(values) < 4:
        return 0.0
    med, mad = _robust_stats(values)
    if med is None:
        return 0.0
    if mad is not None and mad > 1e-9:
        robust_sigma = 1.4826 * mad
        return abs(latest - med) / robust_sigma
    std = float(np.std(np.array(values, dtype=float)))
    if std < 1e-9:
        return 0.0
    return abs(latest - med) / std


def _rule_severity(latest: float, cfg: Dict[str, Any]) -> str:
    c_low = cfg.get('critical_low')
    c_high = cfg.get('critical_high')
    w_low = cfg.get('warning_low')
    w_high = cfg.get('warning_high')
    if c_low is not None and latest < c_low:
        return 'critical'
    if c_high is not None and latest > c_high:
        return 'critical'
    if w_low is not None and latest < w_low:
        return 'warning'
    if w_high is not None and latest > w_high:
        return 'warning'
    return 'normal'


def _persistence_ratio(values: List[float], cfg: Dict[str, Any], lookback: int = 12) -> float:
    if not values:
        return 0.0
    tail = values[-lookback:]
    if not tail:
        return 0.0
    abnormal = 0
    for v in tail:
        sev = _rule_severity(v, cfg)
        if sev in ('warning', 'critical'):
            abnormal += 1
    return abnormal / len(tail)


def _trend_score(values: List[float], latest: float) -> float:
    if len(values) < 3:
        return 0.0
    tail = values[-4:]
    avg_tail = float(np.mean(np.array(tail, dtype=float)))
    denom = max(abs(avg_tail), 1.0)
    return min(abs(latest - avg_tail) / denom, 1.0)


def _metric_anomaly_score(latest: float, history_vals: List[float], cfg: Dict[str, Any]) -> Dict[str, Any]:
    z = _zscore_from_baseline(latest, history_vals)
    persistence = _persistence_ratio(history_vals, cfg)
    trend = _trend_score(history_vals, latest)
    severity = _rule_severity(latest, cfg)

    base = 0.0
    if severity == 'warning':
        base = 45.0
    elif severity == 'critical':
        base = 70.0

    z_component = min(z / 4.0, 1.0) * 20.0
    p_component = persistence * 20.0
    t_component = trend * 10.0
    score = min(base + z_component + p_component + t_component, 100.0)
    return {
        'score': round(float(score), 2),
        'severity': severity,
        'zscore': round(float(z), 3),
        'persistence': round(float(persistence), 3),
        'trend': round(float(trend), 3),
    }


def _iforest_risk(latest_vector: List[float], history_vectors: List[List[float]]) -> float:
    if len(history_vectors) < 20:
        return 0.0
    x = np.array(history_vectors, dtype=float)
    if x.ndim != 2 or x.shape[1] != len(latest_vector):
        return 0.0
    model = IsolationForest(
        n_estimators=150,
        contamination=0.08,
        random_state=42,
        n_jobs=1,
    )
    model.fit(x)
    s = float(model.decision_function(np.array([latest_vector], dtype=float))[0])
    # decision_function > 0 is normal, < 0 outlier. Convert to 0..1 risk.
    return float(np.clip((-s + 0.2) / 0.6, 0.0, 1.0))


def _escalation_policy(final_score: float, critical_count: int, warning_count: int) -> Dict[str, Any]:
    if final_score >= 85 or critical_count >= 2:
        return {
            'level': 'emergency_dispatch',
            'notify': ['doctor', 'emergency_contact', 'patient'],
            'priority': 'max',
            'action': 'Immediate emergency workflow.',
        }
    if final_score >= 70 or critical_count >= 1:
        return {
            'level': 'urgent_doctor_and_contact',
            'notify': ['doctor', 'emergency_contact', 'patient'],
            'priority': 'high',
            'action': 'Urgent doctor review within minutes.',
        }
    if final_score >= 50 or warning_count >= 2:
        return {
            'level': 'doctor_review',
            'notify': ['doctor', 'patient'],
            'priority': 'high',
            'action': 'Doctor review requested, monitor closely.',
        }
    if final_score >= 35:
        return {
            'level': 'patient_recheck',
            'notify': ['patient'],
            'priority': 'normal',
            'action': 'Ask patient to re-measure in 15-30 minutes.',
        }
    return {
        'level': 'monitor',
        'notify': ['patient'],
        'priority': 'low',
        'action': 'No immediate escalation, continue monitoring.',
    }


@app.route('/anomaly-assess', methods=['POST'])
@app.route('/api/anomaly-assess', methods=['POST'])
def anomaly_assess():
    """
    Advanced anomaly scoring endpoint.

    Expects JSON:
    {
      "latest": {"heart_rate": 112, "spo2": 93, "temperature_c": 38.1, "breathing_rate": 23},
      "history": [ {"heart_rate": ..., "spo2": ..., "temperature_c": ..., "breathing_rate": ...}, ... ]
    }
    """
    payload = request.get_json(silent=True) or {}
    latest = payload.get('latest') or {}
    history = payload.get('history') or []
    history_by_metric = payload.get('history_by_metric') or {}
    if (not isinstance(latest, dict) or
            not isinstance(history, list) or
            not isinstance(history_by_metric, dict)):
        return jsonify({
            'error': 'Invalid payload. expected latest(dict), history(list), history_by_metric(dict).'
        }), 400

    metric_results: Dict[str, Any] = {}
    per_metric_scores: List[float] = []
    critical_count = 0
    warning_count = 0

    for key, cfg in _ANOMALY_METRIC_CONFIG.items():
        latest_val = _safe_float(latest.get(key))
        if latest_val is None:
            continue
        raw_hist_vals = history_by_metric.get(key)
        hist_vals: List[float]
        if isinstance(raw_hist_vals, list):
            hist_vals = [v for v in (_safe_float(x) for x in raw_hist_vals) if v is not None]
        else:
            hist_vals = _values_from_history(history, key)
        result = _metric_anomaly_score(latest_val, hist_vals, cfg)
        metric_results[key] = {
            'label': cfg.get('label', key),
            'unit': cfg.get('unit', ''),
            'latest': latest_val,
            **result,
        }
        per_metric_scores.append(result['score'])
        if result['severity'] == 'critical':
            critical_count += 1
        elif result['severity'] == 'warning':
            warning_count += 1

    if not metric_results:
        return jsonify({'error': 'No supported metrics in latest payload.'}), 400

    # Multivariate novelty score.
    ordered_keys = [k for k in _ANOMALY_METRIC_CONFIG.keys() if k in metric_results]
    latest_vector = [float(metric_results[k]['latest']) for k in ordered_keys]
    hist_vectors: List[List[float]] = []
    for row in history:
        if not isinstance(row, dict):
            continue
        vec: List[float] = []
        ok = True
        for k in ordered_keys:
            v = _safe_float(row.get(k))
            if v is None:
                ok = False
                break
            vec.append(v)
        if ok:
            hist_vectors.append(vec)

    iforest_risk = _iforest_risk(latest_vector, hist_vectors)
    avg_metric_risk = float(np.mean(np.array(per_metric_scores, dtype=float))) if per_metric_scores else 0.0
    final_risk = float(np.clip((avg_metric_risk * 0.75) + (iforest_risk * 100.0 * 0.25), 0.0, 100.0))
    policy = _escalation_policy(final_risk, critical_count, warning_count)

    response = {
        'risk_score': round(final_risk, 2),
        'critical_signals': critical_count,
        'warning_signals': warning_count,
        'iforest_risk': round(iforest_risk, 4),
        'metrics': metric_results,
        'policy': policy,
    }
    return jsonify(response), 200

if __name__ == '__main__':
    app.run(debug=True) 