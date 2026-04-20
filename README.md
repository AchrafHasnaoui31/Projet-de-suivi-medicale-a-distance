<div align="center">

<img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" />
<img src="https://img.shields.io/badge/Firebase-FFCA28?style=flat-square&logo=firebase&logoColor=black" />
<img src="https://img.shields.io/badge/Python-3.10+-3776AB?style=flat-square&logo=python&logoColor=white" />
<img src="https://img.shields.io/badge/Flask-000000?style=flat-square&logo=flask&logoColor=white" />
<img src="https://img.shields.io/badge/license-TBD-lightgrey?style=flat-square" />

<br /><br />

# SmartHealth

**Remote patient monitoring platform** — a Flutter mobile app for patients and doctors, backed by Firebase and an optional Python/Flask API for ML inference, file uploads, and transactional email.

</div>

---

## Architecture

| Layer | Tech | Role |
|---|---|---|
| **Mobile app** (`vitalrpm/`) | Flutter 3.x | Cross-platform client (Android/iOS). Patients record vitals, connect wearables, message their doctor, and receive health alerts. Doctors review patients, run assessments, manage appointments, and approve or auto-resolve AI-flagged issues. |
| **Firebase** | Auth · Firestore · Storage | Identity, real-time data, and push workflows. Primary store for profiles (`usermaster`), chat, schedules, health-issue approvals, and medical notes. |
| **Backend API** (`api/`) | Flask · Gunicorn | Vitals forecast/status models, anomaly scoring, profile photo and medical file uploads to VPS disk, and emergency contact email via SMTP. Deployed behind nginx with `/api/` reverse proxy. |

> **Note:** Medical *documents* (files) are stored on the VPS filesystem and exposed via HTTP. Medical *notes* are stored only in Firestore (`patient_medical_notes`) — the API does not create them.

---

## Repository layout

```
implementation/
├── vitalrpm/                   # Flutter app (package name: smarthealth)
│   ├── lib/                    # Screens, services, providers, models
│   ├── lang/                   # en.json  fr.json  ar.json
│   ├── server/profile_photo_api/  # Standalone Flask example (optional)
│   └── pubspec.yaml
├── api/                        # Production Flask API
│   ├── app.py                  # Routes · ML · uploads · email
│   ├── requirements.txt
│   └── pickle/                 # Local scalers (status/forecast)
├── models/                     # Jupyter notebooks / training artifacts (reference)
└── README.md
```

---

## Features

### Patient
- Dashboard, manual vitals entry, measurement history and charts
- Link to doctor via redeemable **link code**; view doctor summary; unlink from settings
- **Medical folder** — files visible/hidden by doctor; Firestore notes with edit and visibility controls
- Appointments and doctor availability calendar
- **Wearables / IoT** hub, activity tracking and goals (Mi Band, BLE)
- Chat with doctor
- Emergency email to configured contact (via API)
- Localized UI: **English**, **French**, **Arabic**

### Doctor
- Patient list, search, and detail views
- Generate **patient link codes** for remote monitoring
- **Health issue approvals** — manual review or auto-approval after a configurable delay (default: 4 minutes)
- Medical folder uploads (VPS) + notes (Firestore) with per-item patient visibility toggle
- Schedule management and blocked-day configuration
- Emergency notification flow to patient's emergency contact

---

## API routes

| Method | Path | Purpose |
|---|---|---|
| `POST` | `/forecast` | ML vitals forecast model |
| `POST` | `/status` | ML vitals status model |
| `POST` | `/api/anomaly-assess` | Anomaly scoring |
| `POST` | `/api/emergency-health-alert` | SMTP email (Bearer token + Firestore rules) |
| `POST` | `/api/upload-profile-photo` | Profile image → disk + public URL |
| `POST` | `/api/medical-files` | Doctor medical file → disk + Firestore metadata |
| `GET` | `/uploads/...` | Serve uploaded files (also handled by nginx) |
| `GET` | `/uploads/medical/...` | Serve medical files (also handled by nginx) |

---

## Configuration

### Flutter — `vitalrpm/lib/environment.dart`

| Key | Purpose |
|---|---|
| `host` | Base URL of the API (e.g. `https://your-domain/`) |
| `profilePhotoViaBackend` | VPS upload vs Firebase Storage (`PROFILE_PHOTO_VIA_BACKEND` dart-define) |
| `emergencyEmailEnabled` | Toggle POST to the emergency endpoint |

Override at build/run time with `--dart-define=KEY=value`. Firebase config (`lib/firebase_options.dart`) must match your project — regenerate with the FlutterFire CLI if you clone the repo.

### Flask API — environment variables

| Variable | Purpose |
|---|---|
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to service account JSON (GCS / Firebase Admin) |
| `PUBLIC_BASE` | Public origin for generated file URLs (e.g. `https://your-domain`) |
| `UPLOAD_DIR` | Writable path for profile photos |
| `MEDICAL_UPLOAD_DIR` | Writable path for medical files |
| `SMTP_*` | Host, port, user, password, from — for emergency email |
| `MAX_UPLOAD_MB` | Request body size limit |

---

## Local development

### Flutter app

```bash
cd vitalrpm
flutter pub get
flutter run
```

Ensure `firebase_options.dart` and platform Firebase configs are valid for your project. Point `Environment.host` at your local server to test ML and upload routes.

### Flask API

```bash
cd api
python3 -m venv .venv
source .venv/bin/activate    # Windows: .venv\Scripts\activate
pip install -r requirements.txt

# Provide credentials: GOOGLE_APPLICATION_CREDENTIALS or api/key.json
export FLASK_APP=app.py
python app.py
```

---

## Deployment

Typical VPS setup:

1. **Install dependencies** from `api/requirements.txt`; run under **Gunicorn** (e.g. a systemd unit).
2. **Configure nginx** — proxy `/api/` to Gunicorn; optionally serve `/uploads/` directly from `UPLOAD_DIR` / `MEDICAL_UPLOAD_DIR`.
3. **Set env vars** in the service manager; restart after any change.
4. **Tighten Firestore rules** — replace the broad-open dev rules with least-privilege rules, especially for `patient_medical_notes`, `usermaster`, and `health_issue_approvals`.
5. **Doctor custom claim** — ensure doctor accounts have `doctorPublicId` set to match `usermaster.doctorId` (see comments in `vitalrpm/firestore.rules`).

---

## Tech stack

**Client**
- Flutter 3.x (Dart ≥ 3.0)
- Firebase: Core, Auth, Firestore, Storage, Performance
- Provider, HTTP, local notifications, BLE (Mi Band), health integrations

**Server**
- Python 3.10+ (3.12 tested) — Flask, Gunicorn
- NumPy, scikit-learn, XGBoost (forecast / status / anomaly models)
- Google Cloud Storage (hybrid status model blob)
- `firebase-admin` for token verification and Firestore

---

## Security & privacy

- Never commit real credentials — treat uploaded paths and API keys as secrets.
- The catch-all Firestore dev rule does **not** replace proper security rules for production.
- Clinical use requires compliance with local healthcare regulations. This README does not constitute legal advice.

---

## Troubleshooting

**404 on uploads / profile photo**
Ensure the deployed `app.py` includes the upload routes and nginx forwards `/api/` to Gunicorn.

**Alerts auto-approved unexpectedly**
Default delay is 4 minutes. The transition to `auto_approved` runs when the **patient** app processes pending issues (e.g. on home load) — not at an exact wall-clock time if the app is closed.

**Python / NumPy version errors**
Use Python 3.10+. `requirements.txt` avoids obsolete pins incompatible with 3.12.

---

## Acknowledgements

Built with Flutter, Firebase, Flask, and the open-source ML ecosystem referenced in `api/requirements.txt`.

---

Copyright preserved:Licence MIT

@@Team
