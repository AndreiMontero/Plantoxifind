# PlanToxiFind

An offline-first toxic plant identification and botanical safety triage application tailored to Philippine flora (NCR-focused), combining an on-device **EfficientNet-B0 TensorFlow Lite** vision model with an **AWS Serverless** community and expert verification platform and a **Next.js** Admin Portal.

---

## Architecture Overview

- **`mobile/`** — Flutter application (Android & iOS)
  - Real-time camera & gallery plant identification running **100% on-device via EfficientNet-B0 TFLite** (`mobile/assets/model/plant_classifier.tflite`).
  - Offline toxicology lookup, first-aid protocols, local scans history, and community forum.
- **`backend/`** — AWS SAM serverless backend (Python 3.11)
  - Amazon API Gateway (REST API with Cognito JWT Authorizer and stage throttling)
  - AWS Lambda handlers (plant catalog, submissions, comments, moderation, expert review, GBIF taxonomy verification)
  - Amazon DynamoDB, Amazon S3, Amazon Cognito, and Amazon Rekognition
- **`admin/`** — Next.js 14 Admin & Dataset Management Portal
  - Botanist accreditation approvals, report moderation, audit logs, dataset curation queue, and analytics.

---

## Setup & Configuration

All live endpoints, Cognito IDs, and bucket names are externalized so no account credentials are stored in source control.

### 1. Deploy Backend (AWS SAM)
```bash
cd backend
sam build
sam deploy --guided
```
Note the outputted `ApiUrl`, `UserPoolId`, `UserPoolClientId`, and S3 upload bucket name.

### 2. Run / Build Mobile App (Flutter)
Copy the template file and fill in your deployed AWS outputs:
```bash
cd mobile
cp env.example.json env.json
flutter pub get
flutter run --dart-define-from-file=env.json
```
To build a release APK:
```bash
flutter build apk --release --dart-define-from-file=env.json
```
*(Without `env.json`, on-device EfficientNet-B0 plant scanning still runs locally; cloud-backed Auth, Community, and Encyclopedia sync require a configured AWS backend.)*

### 3. Run Admin Web Portal (Next.js)
```bash
cd admin
cp .env.example .env.local
# Edit .env.local with your deployed API Gateway & Cognito values
npm install
npm run dev
```

---

## Dataset Preparation Scripts
- `clean_dataset.py` — Filters corrupted, low-resolution, blurry, blank, or duplicate plant images.
- `ai_clean_dataset.py` — Uses EfficientNet-B0 feature embeddings and cosine similarity to quarantine visual outliers before training.



## PlanToxiFind Members

Developers

* **Andrei Ken Montero** – [@AndreiMontero](https://github.com/AndreiMontero)
* **Wael Abdul Barek** – [@username](https://github.com/waelabdul123)
* **Rayvince Silva Dar** – [@username](https://github.com/b54ns)
