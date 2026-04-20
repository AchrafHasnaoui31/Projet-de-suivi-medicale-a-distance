# SmartHealth

Remote patient monitoring platform: a **Flutter** mobile app for patients and doctors, backed by **Firebase** (Auth, Firestore, Storage) and an optional **Python/Flask** API for ML inference, file uploads, and transactional email.

---

## Overview

| Layer | Role |
|--------|------|
| **Mobile app** (`vitalrpm/`) | Cross-platform client (Android/iOS). Patients record vitals, connect wearables, message their doctor, and receive health alerts. Doctors review patients, assessments, appointments, and approve or auto-resolve AI-flagged issues. |
| **Firebase** | Identity, real-time data, push-oriented workflows. Primary store for profiles (`usermaster`), chat, schedules, health-issue approvals, medical **notes**, and more. |
| **Backend API** (`api/`) | Flask service: vitals **forecast** / **status** models, **anomaly** scoring, **profile photo** and **medical file** uploads to disk, **emergency contact** email via SMTP. Often deployed behind **nginx** with `/api/` reverse proxy. |

Medical **documents** (files) are stored on the VPS filesystem and exposed via HTTP; medical **notes** are stored only in **Firestore** (`patient_medical_notes`).

---

## Repository layout

```
implementation/
├── vitalrpm/                 # Flutter app (package name: smarthealth)
│   ├── lib/                  # Screens, services, providers, models
│   ├── lang/                 # en.json, fr.json, ar.json
│   ├── server/profile_photo_api/   # Standalone Flask example (optional)
│   └── pubspec.yaml
├── api/                      # Production-oriented Flask API
│   ├── app.py                # Routes + ML + uploads + email
│   ├── requirements.txt
│   └── pickle/               # Local scalers (status/forecast)
├── models/                   # Jupyter notebooks / training artifacts (reference)
└── README.md                 # This file
```

---

## Tech stack

**Client**

- Flutter 3.x (Dart ≥ 3.0)
- Firebase: Core, Auth, Firestore, Storage, Performance
- Provider, HTTP, local notifications, BLE (e.g. Mi Band), health integrations

**Server**

- Python 3.10+ (3.12 tested)
- Flask, Gunicorn
- NumPy, scikit-learn, XGBoost (forecast / status / anomaly)
- Google Cloud Storage (hybrid status model blob), `firebase-admin` for token verification and Firestore where used server-side

---

## Main features

### Patients

- Dashboard, manual vitals, measurement history and charts
- Linked **doctor** via redeemable **link code**; view doctor summary; **unlink** from settings / “My doctor”
- **Medical folder** (files visible or hidden by doctor; Firestore notes with edit + visibility)
- **Appointments** and doctor availability
- **Wearables / IoT** hub, activity and goals
- **Chat** with doctor
- **Emergency** email to configured contact (via API when enabled)
- Localized UI: **English**, **French**, **Arabic**

### Doctors

- Patient list, search, detail views
- Generate **patient link codes** for remote monitoring
- **Health issue approvals**: pending AI/threshold alerts; **auto-approval** after a configured delay (default **4 minutes**) when the patient app runs the expiry sweep
- **Medical folder** uploads (VPS) + **notes** (Firestore) with per-item visibility to patient
- Schedule / blocked days for appointments
- Emergency notification flow to patient emergency contact where applicable

### Backend API routes (illustrative)

| Method | Path | Purpose |
|--------|------|---------|
| POST | `/forecast`, `/status` | ML prediction from vitals |
| POST | `/api/anomaly-assess`, `/anomaly-assess` | Anomaly scoring |
| POST | `/api/emergency-health-alert` | SMTP email (Bearer token + Firestore rules) |
| POST | `/api/upload-profile-photo` | Profile image → disk + public URL |
| POST | `/api/medical-files` | Doctor medical file → disk + Firestore metadata |
| GET | `/uploads/...`, `/uploads/medical/...` | Serve uploaded files (often also handled by nginx) |

> **Note:** Medical **notes** are **not** created by this API; the app writes directly to Firestore.

---

## Configuration (Flutter)

Key settings live in `vitalrpm/lib/environment.dart`:

- **`host`** — Base URL of your API (e.g. `https://your-domain/`).
- **`profilePhotoViaBackend`** — Use VPS upload vs Firebase Storage (`PROFILE_PHOTO_VIA_BACKEND` dart-define).
- **`emergencyEmailEnabled`** — Toggle POST to emergency endpoint.
- AI chat / Mi Band — optional `dart-define` values as documented in that file.

Override at build/run time with `--dart-define=KEY=value` as needed.

**Firebase:** `lib/firebase_options.dart` must match your Firebase project; use FlutterFire CLI to regenerate if you clone the repo.

---

## Configuration (API)

Typical environment variables (see `api/app.py` and deployment docs):

| Variable | Purpose |
|----------|---------|
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to service account JSON (GCS / Firebase Admin) |
| `PUBLIC_BASE` | Public origin for generated file URLs (e.g. `https://your-domain`) |
| `UPLOAD_DIR`, `MEDICAL_UPLOAD_DIR` | Writable paths for uploads |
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

Ensure `firebase_options.dart` and platform Firebase configs are valid for your project.

### Flask API

```bash
cd api
python3 -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
# Provide credentials: GOOGLE_APPLICATION_CREDENTIALS or api/key.json for GCS
export FLASK_APP=app.py
python app.py
```

Point the app’s `Environment.host` at your local server if you test ML/upload routes.

---

## Deployment (typical VPS)

1. Install dependencies from `api/requirements.txt`; run under **Gunicorn** (e.g. systemd unit).
2. Configure **nginx**: proxy `/api/` (and optionally serve `/uploads/` from the same paths as `UPLOAD_DIR` / `MEDICAL_UPLOAD_DIR`).
3. Set env vars in the service manager; restart after changes.
4. **Firestore rules**: replace broad-open rules with least-privilege rules before production (especially for `patient_medical_notes`, `usermaster`, and `health_issue_approvals`).
5. Doctors using doctor-only features need the **`doctorPublicId`** custom claim set to match `usermaster.doctorId` (see comments in `vitalrpm/firestore.rules`).

---

## Security and privacy

- Treat uploaded paths and API keys as secrets; never commit real credentials.
- The catch-all Firestore rule in development **does not** replace proper security rules for production.
- Clinical use requires compliance with local healthcare regulations; this README does not constitute legal advice.

---

## Troubleshooting

- **404 on uploads / profile photo:** Ensure the deployed `app.py` includes the upload routes and nginx forwards `/api/` to Gunicorn.
- **Auto-approved alerts:** Default delay is **4 minutes**; transition to `auto_approved` runs when the **patient** app processes pending issues (e.g. on home load), not necessarily at an exact wall-clock time if the app is closed.
- **Python / numpy version:** Use Python 3.10+; `requirements.txt` avoids obsolete pins incompatible with 3.12.

---

## License

Specify your license here (not set in this template).

---

## Acknowledgments

Built with Flutter, Firebase, Flask, and the open-source ML ecosystem referenced in `api/requirements.txt`.
