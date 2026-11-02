# SmartHealth — Remote Medical Monitoring Platform

> A cross-platform remote patient monitoring prototype combining Flutter, Firebase, Flask, and machine learning to help patients and doctors follow vital-sign trends, manage medical information, and respond to health alerts.

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev/)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20Storage-FFCA28?style=flat-square&logo=firebase&logoColor=111827)](https://firebase.google.com/)
[![Python](https://img.shields.io/badge/Python-3.10%2B-3776AB?style=flat-square&logo=python&logoColor=white)](https://www.python.org/)
[![Flask](https://img.shields.io/badge/Flask-API-000000?style=flat-square&logo=flask&logoColor=white)](https://flask.palletsprojects.com/)
[![XGBoost](https://img.shields.io/badge/ML-XGBoost-EC2D01?style=flat-square)](https://xgboost.readthedocs.io/)

## Table of contents

- [Project overview](#project-overview)
- [Why this project matters](#why-this-project-matters)
- [Objectives](#objectives)
- [Architecture](#architecture)
- [Functional scope](#functional-scope)
- [Patient workflows](#patient-workflows)
- [Doctor workflows](#doctor-workflows)
- [Machine-learning pipeline](#machine-learning-pipeline)
- [Repository structure](#repository-structure)
- [Technology stack](#technology-stack)
- [Local development](#local-development)
- [Configuration](#configuration)
- [API surface](#api-surface)
- [Data and privacy model](#data-and-privacy-model)
- [Deployment](#deployment)
- [Testing and quality](#testing-and-quality)
- [Engineering decisions](#engineering-decisions)
- [Known limitations](#known-limitations)
- [Roadmap](#roadmap)
- [Safety and responsible use](#safety-and-responsible-use)
- [Contributing](#contributing)
- [License](#license)

## Project overview

SmartHealth explores how a remote-monitoring product can connect a mobile experience, real-time cloud data, and predictive services without forcing all responsibilities into one codebase.

The platform has three cooperating layers:

1. **Flutter mobile application** for patient and doctor workflows.
2. **Firebase services** for identity, real-time application data, storage, and cloud-backed collaboration.
3. **Python/Flask API** for model inference, anomaly assessment, file workflows, and emergency email notifications.

The project also includes research notebooks and serialized model artifacts used to experiment with vital-sign forecasting and health-status assessment.

## Why this project matters

Remote care creates an information-flow problem rather than only a UI problem. Patients generate measurements over time, doctors need context instead of isolated values, and abnormal trends may require attention before a scheduled appointment.

This project addresses that challenge by exploring:

- A single mobile workflow for recording and reviewing health information.
- Patient-doctor linking through controlled codes rather than hard-coded relationships.
- Historical measurements and visual feedback instead of one-off readings.
- Predictive services that can surface trends for human review.
- Medical-file and emergency-contact workflows connected to the monitoring experience.
- Multilingual access for English, French, and Arabic users.

The goal is not to automate medical decisions. The goal is to create an engineering foundation where data can be collected, contextualized, reviewed, and improved safely.

## Objectives

### Product objectives

- Give patients a clear view of their measurements, appointments, health issues, and communication channels.
- Give doctors a structured view of connected patients and their monitoring context.
- Make abnormal or concerning signals visible through explicit review workflows.
- Support communication, medical documents, and emergency contacts in one product flow.

### Technical objectives

- Keep mobile presentation, cloud persistence, and ML inference separated.
- Make model inference callable through explicit API endpoints.
- Keep configuration and credentials outside source code.
- Support iterative experimentation through notebooks and versioned artifacts.
- Create a path from prototype to a tested, observable, privacy-conscious platform.

## Architecture

```text
┌─────────────────────────────────────────────────────────────┐
│                    Flutter mobile client                    │
│  Patient UI · Doctor UI · Charts · Chat · Notifications     │
│  Localization · Wearables · Appointments · Medical folder   │
└───────────────┬──────────────────────────┬──────────────────┘
                │                          │
                │ Firebase SDK             │ HTTP API
                ▼                          ▼
┌──────────────────────────┐   ┌─────────────────────────────┐
│ Firebase                  │   │ Flask API                    │
│ Auth                      │   │ Forecast inference           │
│ Firestore                 │   │ Status inference             │
│ Storage                   │   │ Anomaly assessment           │
│ Rules and indexes         │   │ File upload workflows         │
└──────────────────────────┘   │ Emergency email workflow     │
                               └──────────────┬──────────────┘
                                              │
                                              ▼
                               ┌─────────────────────────────┐
                               │ ML artifacts and preprocessing│
                               │ XGBoost models · scalers      │
                               │ Research notebooks            │
                               └─────────────────────────────┘
```

### Responsibility boundaries

| Layer | Responsibility | Deliberate boundary |
|---|---|---|
| Flutter | User interaction, navigation, local presentation, device capabilities | Does not contain the model-training workflow |
| Firebase | Authentication, real-time records, storage, synchronization | Rules must enforce least privilege before production |
| Flask API | Inference, anomaly scoring, uploads, transactional email | Does not replace clinical review |
| ML assets | Forecasting and status-assessment experiments | Require evaluation, versioning, and monitoring |
| Deployment infrastructure | Reverse proxy, process supervision, secrets, file serving | Must protect uploads and service credentials |

## Functional scope

### Patient capabilities

- Create and manage a patient profile.
- Record and review vital measurements.
- View trends and health-status information.
- Connect to a doctor using a redeemable link code.
- View doctor information and unlink when necessary.
- Access appointments and availability information.
- Communicate with the doctor through chat.
- Manage a medical folder with files and notes.
- Configure an emergency contact.
- Receive notifications and health-issue updates.
- Use English, French, or Arabic localization.
- Connect supported wearable or BLE workflows where configured.

### Doctor capabilities

- Review connected patients.
- Search and open patient details.
- Generate patient link codes.
- Review measurements, trends, and health issues.
- Approve or resolve flagged health issues.
- Configure automatic issue handling after a delay.
- Manage appointments and blocked days.
- Upload medical files and control visibility metadata.
- Maintain medical notes and patient-facing visibility.
- Trigger emergency notification workflows when configured.

## Patient workflows

### 1. Registration and identity

The patient authenticates through Firebase Authentication. Profile information is stored in the application data layer with a clear separation between identity, profile metadata, and medical records.

### 2. Doctor connection

A doctor generates a link code and a patient redeems it. This avoids manually editing relationships and creates a more explicit connection workflow. A production implementation should add expiration, one-time use, abuse prevention, and audit history for these codes.

### 3. Measurement and trend review

The patient can enter or synchronize measurements. The application presents historical context so that a doctor or patient can reason about changes over time rather than relying on a single value.

### 4. Health issue lifecycle

A health issue can be surfaced for review, then handled manually by a doctor or transitioned through a configured automatic path. The current prototype includes a default delay for automatic handling; this is a workflow convenience, not a medical safety guarantee.

### 5. Medical folder

The application separates uploaded medical files from medical notes. Files are handled through the backend upload workflow, while notes and visibility metadata are stored in Firestore. This distinction is important for access control, retention, and audit requirements.

## Doctor workflows

### Patient overview

Doctors can review connected patients and navigate to patient-specific monitoring information. A production dashboard should make data freshness, missing measurements, model confidence, and unresolved issues explicit.

### Health issue review

The doctor-facing workflow supports human review of health issues. This is intentionally designed as an assistive flow: the model or anomaly service can surface a signal, but a qualified professional remains responsible for interpretation and action.

### Schedule management

Doctors can manage availability, appointments, and blocked days. This creates a foundation for combining monitoring alerts with real-world consultation capacity.

### Medical information sharing

Medical files and notes can have visibility controls. Before production use, every access path should be backed by server-side authorization, audit events, malware scanning, retention rules, and explicit consent.

## Machine-learning pipeline

The repository contains notebooks and model artifacts for two main ML directions:

1. **Vital-sign forecasting**: estimate future values from historical measurements.
2. **Health-status assessment**: transform measurements and derived features into a status or risk-oriented output.

A simplified inference flow is:

```text
Historical measurements
        │
        ▼
Validation and feature preparation
        │
        ▼
Scaler / preprocessing artifact
        │
        ▼
Forecast or status model
        │
        ▼
API response with result and metadata
        │
        ▼
Flutter presentation for human review
```

### ML engineering priorities

A credible production ML workflow must add more than a serialized model:

- Dataset provenance and reproducible training scripts.
- Clear train/validation/test separation.
- Metrics selected for the clinical or operational objective.
- Confidence intervals or calibrated uncertainty where appropriate.
- Model cards explaining intended use and failure modes.
- Drift monitoring for changes in population and sensor behavior.
- Versioned artifacts and rollback capability.
- Human review and escalation policies.
- Bias and subgroup evaluation.

The current repository is a prototype and should not be interpreted as clinically validated merely because inference endpoints exist.

## Repository structure

```text
Projet-de-suivi-medicale-a-distance/
├── app/
│   └── implementation/
│       ├── api/
│       │   ├── app.py                    # Flask routes and inference workflows
│       │   ├── requirements.txt          # Python API dependencies
│       │   ├── models/                   # API-side model artifacts
│       │   ├── scalers/                  # Preprocessing artifacts
│       │   └── runtime.txt               # Hosting/runtime hint
│       ├── models/
│       │   ├── vitalrpm-hybrid-health-status-assessment-model.ipynb
│       │   ├── vitalrpm-vital-sign-forecasting-model.ipynb
│       │   └── xgb_forecasting_model.json
│       ├── tools/
│       │   └── set_doctor_claim.py       # Operational Firebase claim helper
│       └── vitalrpm/                     # Flutter application
│           ├── lib/                      # Screens, services, models, providers
│           ├── lang/                     # English, French, Arabic resources
│           ├── assets/                   # Images and branding
│           ├── android/                  # Android project configuration
│           ├── firebase.json
│           ├── firestore.rules
│           ├── firestore.indexes.json
│           └── pubspec.yaml
├── PFA2_Rapport_V2.pdf                   # Project report
└── README.md
```

## Technology stack

### Mobile

- Flutter and Dart.
- Firebase Core, Authentication, Firestore, Storage, and related integrations.
- Provider or equivalent application-state patterns used by the client.
- HTTP communication with the Flask API.
- Local notifications and device integrations where configured.
- BLE/wearable and health-data integrations where supported by the build.

### Backend

- Python 3.10+.
- Flask for HTTP endpoints.
- Gunicorn for a production process model.
- NumPy, scikit-learn, and XGBoost for inference.
- Firebase Admin SDK for trusted server-side operations.
- SMTP integration for emergency notification workflows.

### Infrastructure

- VPS deployment model.
- Nginx reverse proxy.
- Environment-based configuration.
- Filesystem-backed upload directories in the current prototype.

## Local development

### Prerequisites

Install the following tools before starting:

- Flutter SDK compatible with the project configuration.
- Dart SDK provided by Flutter.
- Android Studio or another supported Flutter target.
- Python 3.10 or newer.
- Git.
- A Firebase project for authentication and Firestore-backed development.

### Clone the repository

```bash
git clone https://github.com/AchrafHasnaoui31/Projet-de-suivi-medicale-a-distance.git
cd Projet-de-suivi-medicale-a-distance
```

### Run the Flask API

```bash
cd app/implementation/api
python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
python app.py
```

On Windows PowerShell, activate the environment with:

```powershell
.venv\Scripts\Activate.ps1
```

The API host and port depend on the implementation in `app.py`. Configure the Flutter client to point to the reachable API URL rather than assuming that a mobile emulator can use `localhost` directly.

### Run the Flutter app

```bash
cd app/implementation/vitalrpm
flutter pub get
flutter run
```

For an Android emulator, the API address may need to use the emulator host alias rather than `127.0.0.1`. For a physical device, use a reachable development machine address and a trusted local network.

### Run notebooks

Open the notebooks under `app/implementation/models` with Jupyter or an IDE that supports notebooks. Use a separate research environment and record dataset versions, preprocessing assumptions, metrics, and artifact paths for every meaningful experiment.

## Configuration

### Flutter configuration

The client includes environment-oriented configuration for values such as:

- API base URL.
- Whether profile photos use the backend or Firebase Storage.
- Whether emergency email calls are enabled.
- Firebase project configuration.

Prefer build-time values or a local, ignored configuration file:

```bash
flutter run \
  --dart-define=API_HOST=http://10.0.2.2:5000 \
  --dart-define=EMERGENCY_EMAIL_ENABLED=false
```

Use the exact keys expected by the current Flutter configuration. Do not commit production Firebase configuration, private keys, SMTP passwords, or service-account files.

### Flask API configuration

The API may require environment variables such as:

| Variable | Purpose |
|---|---|
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to a Firebase/Google service-account file outside Git |
| `PUBLIC_BASE` | Public origin used when generating file URLs |
| `UPLOAD_DIR` | Writable directory for profile uploads |
| `MEDICAL_UPLOAD_DIR` | Writable directory for medical files |
| `MAX_UPLOAD_MB` | Request/upload size limit |
| `SMTP_HOST` | SMTP server hostname |
| `SMTP_PORT` | SMTP server port |
| `SMTP_USER` | SMTP username |
| `SMTP_PASSWORD` | SMTP password stored in a secret manager |
| `SMTP_FROM` | Approved sender address |

The exact variable names should be verified against `app/implementation/api/app.py` before deployment.

### Secrets checklist

Before publishing or deploying:

- Remove passwords and credentials from tracked files.
- Rotate any credential that may have been committed historically.
- Keep service-account JSON outside the repository.
- Use GitHub Actions secrets or a deployment secret manager.
- Avoid logging tokens, medical content, or SMTP credentials.
- Review Git history, not only the current working tree.

## API surface

The current API contains model, anomaly, upload, and notification-oriented routes. Verify request schemas directly in `app/implementation/api/app.py` because this README intentionally documents the conceptual contract rather than inventing payload examples.

| Method | Route | Purpose |
|---|---|---|
| `POST` | `/forecast` | Vital-sign forecasting inference |
| `POST` | `/status` | Health-status assessment inference |
| `POST` | `/api/anomaly-assess` | Anomaly or risk-oriented assessment |
| `POST` | `/api/emergency-health-alert` | Emergency email workflow |
| `POST` | `/api/upload-profile-photo` | Profile photo upload workflow |
| `POST` | `/api/medical-files` | Medical-file upload and metadata workflow |
| `GET` | `/uploads/...` | Serves configured uploaded assets |
| `GET` | `/uploads/medical/...` | Serves configured medical assets |

### API hardening required

- Validate content types, payload sizes, and numeric ranges.
- Authenticate every sensitive endpoint.
- Authorize access to the specific patient resource on the server.
- Return consistent error schemas without leaking internal paths.
- Add request IDs and structured audit events.
- Rate-limit email and upload endpoints.
- Scan uploaded files and restrict allowed extensions.
- Avoid exposing medical files through guessable URLs.

## Data and privacy model

The project handles data that may be sensitive or health-related. A professional deployment must treat privacy as an architectural requirement, not a final checklist item.

### Data categories

- Identity and authentication data.
- Patient profile information.
- Vital measurements and derived model outputs.
- Doctor-patient relationship metadata.
- Appointments and availability.
- Chat and notification data.
- Medical notes and uploaded files.
- Emergency contact details.

### Recommended controls

- Least-privilege Firestore rules.
- Server-side authorization for every patient-specific API request.
- Explicit consent and revocation workflows.
- Encryption in transit and at rest.
- Data retention and deletion policies.
- Audit logs for medical-file and note access.
- Separate development, staging, and production Firebase projects.
- Pseudonymized data for ML experimentation.
- Backups with tested restoration procedures.
- No real patient data in notebooks, screenshots, fixtures, or logs.

### Firestore rules

The repository includes Firestore rules and indexes. Treat development rules as untrusted until reviewed. Before production use, test rules with the Firebase emulator and create negative cases for:

- A patient reading another patient's measurements.
- A patient modifying doctor-only records.
- A doctor reading an unconnected patient.
- A user changing ownership fields.
- A client bypassing visibility flags.
- An unauthenticated request accessing any protected collection.

## Deployment

A typical prototype deployment uses a VPS with Gunicorn behind Nginx:

```text
Internet
   │
   ▼
Nginx HTTPS termination and routing
   │
   ├── /api/  ──> Gunicorn ──> Flask application
   └── /uploads/ ──> controlled file storage
```

### Deployment sequence

1. Provision an isolated server and restricted system user.
2. Install the supported Python runtime and dependencies.
3. Store secrets in the process manager or a secret store.
4. Run Flask through Gunicorn, not the development server.
5. Configure Nginx with HTTPS, body-size limits, and restrictive headers.
6. Configure upload directories with non-public permissions where possible.
7. Apply Firestore rules and indexes from a reviewed environment.
8. Enable logs, health checks, backups, and alerting.
9. Test authentication, authorization, upload rejection, and failure recovery.
10. Document rollback and credential-rotation procedures.

### Production readiness gate

Do not call the system production-ready until the following are demonstrated:

- Reproducible build and deployment.
- Automated API tests.
- Mobile smoke tests on supported devices.
- Security review of Firestore rules and API authorization.
- Model evaluation with documented datasets and metrics.
- Observability and incident response.
- Privacy, retention, and consent decisions approved by the responsible organization.

## Testing and quality

The current repository is a prototype with room to expand automated validation. A mature test strategy should include:

### Backend tests

- Unit tests for preprocessing and inference adapters.
- Route tests for valid and invalid payloads.
- Authentication and authorization tests.
- Upload type, size, and path traversal tests.
- SMTP failure and retry tests.
- Contract tests for mobile/API integration.

### Flutter tests

- Widget tests for patient and doctor critical flows.
- Provider/service tests for state transitions.
- Golden tests for key dashboards where visual stability matters.
- Integration tests for authentication, linking, measurements, and issue review.

### ML tests

- Schema validation for inference inputs.
- Regression tests for preprocessing.
- Artifact compatibility checks.
- Metric thresholds on a fixed evaluation set.
- Drift and missing-data checks.
- Tests proving that invalid or incomplete measurements fail safely.

### Security tests

- Firebase Emulator Suite rule tests.
- Dependency and secret scanning.
- Static analysis and linting.
- Negative authorization tests.
- File upload abuse tests.
- Rate-limit and replay tests for link codes and emergency endpoints.

## Engineering decisions

### Why Flutter

Flutter provides a single mobile codebase for patient and doctor experiences while preserving access to device capabilities such as notifications, BLE, and health integrations.

### Why Firebase

Firebase reduces the infrastructure required for authentication, real-time synchronization, and mobile-oriented data workflows. The trade-off is that rules, indexes, environment separation, and provider coupling must be treated as first-class engineering concerns.

### Why a separate Flask API

Model inference, file handling, and emergency email workflows have different security and operational needs from the mobile client. A separate API makes those responsibilities explicit and allows them to evolve independently.

### Why notebooks plus serialized artifacts

Notebooks are useful for research iteration and communicating experiments. Serialized artifacts make inference reproducible at runtime. The next step is to add a formal training pipeline and model registry so artifacts are traceable to data, code, and metrics.

## Known limitations

- The project is not clinically validated.
- Model quality, calibration, and subgroup performance require documented evaluation.
- The current prototype needs stronger automated tests.
- File storage on a VPS filesystem requires hardening, backup, access control, and retention policies.
- Development Firebase rules must not be reused without a security review.
- Client-side workflows cannot be trusted as the only authorization layer.
- Automatic health-issue transitions must not be interpreted as clinical decisions.
- The repository may contain sensitive-looking operational artifacts; audit and rotate any credential before reuse.
- Exact API payload schemas and model assumptions should be verified against the implementation.

## Roadmap

### Phase 1 — Stabilize the prototype

- Remove and rotate exposed secrets.
- Add a documented local `.env.example` without real values.
- Add API health checks and structured logging.
- Add Flutter, Flask, and Firestore rule test baselines.
- Document supported Flutter, Python, Android, and Firebase versions.

### Phase 2 — Secure the data flows

- Enforce server-side authentication and patient-level authorization.
- Replace development Firestore rules with least-privilege rules.
- Add consent, deletion, retention, and audit workflows.
- Secure uploads with scanning, private storage, signed URLs, and metadata validation.
- Add rate limiting and abuse protection for link codes and notifications.

### Phase 3 — Make ML evidence-based

- Rebuild training into reproducible scripts or pipelines.
- Add model cards and evaluation reports.
- Track model versions and datasets.
- Add confidence, calibration, drift, and missing-data handling.
- Add clinician review feedback without silently relabeling ground truth.

### Phase 4 — Operate reliably

- Containerize the API and define staging/production environments.
- Add CI for tests, linting, dependency checks, and secret scanning.
- Add monitoring for API latency, error rates, queue/email failures, and model drift.
- Add backup/restore drills and rollback documentation.
- Add accessibility and offline-first considerations for mobile users.

## Safety and responsible use

This repository is an engineering and research prototype. It is **not** a medical device, diagnostic system, emergency service, or substitute for a qualified healthcare professional.

- Do not use predictions to make unsupervised clinical decisions.
- Do not upload real patient data to development environments.
- Validate models and workflows with qualified domain experts before deployment.
- Follow applicable healthcare, privacy, security, and data-retention requirements in the target jurisdiction.
- Provide clear user communication when data is missing, delayed, uncertain, or unavailable.

## Contributing

Contributions should preserve the project's safety and technical clarity.

1. Create a focused branch.
2. Describe the user or engineering problem being addressed.
3. Add or update tests where behavior changes.
4. Avoid real credentials and personal health data.
5. Update the README when architecture or operational behavior changes.
6. Open a pull request with validation steps, limitations, and screenshots when relevant.

## License

No clear open-source license should be assumed unless a license file is added to the repository. Until then, treat the project as all rights reserved by its author and request permission before redistribution.

## Author

**Achraf Hasnaoui**

- GitHub: [AchrafHasnaoui31](https://github.com/AchrafHasnaoui31)
- Repository: [Projet-de-suivi-medicale-a-distance](https://github.com/AchrafHasnaoui31/Projet-de-suivi-medicale-a-distance)
