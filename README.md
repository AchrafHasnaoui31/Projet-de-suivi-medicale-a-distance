# Remote Medical Monitoring

Remote health monitoring project combining a Flutter mobile application, Firebase, a Python/Flask API, and machine-learning models for vital-sign forecasting and health-status assessment.

## Problem addressed

Remote care produces time-series health data that is difficult to interpret continuously. This project explores how a mobile interface, an API, and predictive models can work together to surface trends and support earlier clinical attention without pretending to replace medical diagnosis.

## Architecture

- **Flutter app**: patient and doctor workflows, dashboards, notifications, localization, wearable integrations, and Firebase access.
- **Firebase**: authentication, Firestore, storage, and real-time application data.
- **Python API**: forecasting, status assessment, anomaly scoring, uploads, and emergency email workflows.
- **ML assets**: notebooks, XGBoost artifacts, and preprocessing scalers.

## Repository map

- `app/implementation/vitalrpm`: Flutter client.
- `app/implementation/api`: Flask service and model artifacts.
- `app/implementation/models`: research notebooks and training assets.
- `app/implementation/tools`: operational scripts.

## Local development

```bash
cd app/implementation/vitalrpm
flutter pub get
flutter run
```

```bash
cd app/implementation/api
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python app.py
```

Use environment variables for Firebase credentials, SMTP settings, upload paths, and API URLs. Never commit credentials or personal health data.

## Problems solved

- Connects mobile monitoring workflows to model-serving infrastructure.
- Turns raw vital-sign streams into forecasts and status indicators.
- Supports English, French, and Arabic access.
- Separates model development from API delivery and mobile presentation.

## Roadmap

- Add model cards, validation metrics, confidence intervals, and drift monitoring.
- Add authentication, consent management, and strict data minimization.
- Add automated API and mobile integration tests.
- Version models through a registry and add clinician review workflows.
- Harden Firestore rules and file access before any real deployment.

## Safety note

This is a research and engineering prototype, not a medical device or diagnostic system. Predictions require clinical validation before real-world medical use.

## Status

Prototype combining applied machine learning, mobile engineering, and API integration.