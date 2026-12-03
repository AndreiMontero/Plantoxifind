# PlanToxiFind – Implementation Stack Document

This document defines the **reference implementation stack** for PlanToxiFind. It is intended to guide system development while remaining flexible. All technologies listed here are recommendations and may be substituted if functional and non-functional requirements in the PRD are fully satisfied.

---

## 1. Design Principles

- Offline-first and safety-focused
- No cloud-based automated AI inference
- Serverless backend to minimize operational overhead
- Human-in-the-loop expert validation
- Simple, explainable architecture suitable for academic defense

---

## 2. Client Application Stack (Mobile)

### 2.1 Framework
**Flutter (Dart)**

**Rationale**
- Single codebase for Android and iOS
- Strong camera and ML plugin ecosystem
- Good performance for on-device inference
- Rapid iteration and modular UI development

### 2.2 Supported Platforms
- Android
- iOS

### 2.3 On-device AI

**Framework**
- TensorFlow Lite

**Model**
- EfficientNet-B0 (quantized)

**Usage**
- Runs entirely on-device
- Produces class probabilities and confidence score
- No network dependency for inference

### 2.4 Mobile Features and Libraries

- Camera access (Flutter camera plugin)
- Local persistent storage for offline submission queue
- Secure storage for authentication tokens
- In-app notification handling

---

## 3. Backend Stack (Serverless AWS)

### 3.1 API Layer
**Amazon API Gateway (REST API)**

- Handles request routing
- Integrates with authentication

### 3.2 Backend Logic
**AWS Lambda (Python runtime)**

**Responsibilities**
- Handle plant submission metadata
- Manage expert review queues
- Store and retrieve plant information
- Trigger in-app notifications
- Manage confidence threshold configuration

### 3.3 Database
**Amazon DynamoDB**

**Core Tables (Logical)**
- Users
- Plants (NCR-only dataset)
- Submissions
- ExpertReviews
- TrainingQueue

### 3.4 Object Storage
**Amazon S3**

**Stored Assets**
- Submitted plant images (multiple angles)
- Verified dataset images
- TensorFlow Lite model files

### 3.5 Authentication and Authorization
**Amazon Cognito**

**Roles**
- Regular User
- Expert
- Admin

### 3.6 Notifications
**Amazon DynamoDB (`PlanToxiFindNotifications`)**

**Purpose**
- Store and serve in-app notifications when expert verification, comments, or moderation events occur

---

## 4. Admin System Stack (Web)

### 4.1 Frontend Framework
**Next.js 14 (React + TypeScript)**

**Rationale**
- Suitable for dashboards and admin tools
- Easy integration with AWS APIs
- **Libraries used**: `lucide-react` (icons), `tailwindcss` (styling), `recharts` (charts)

### 4.2 Styling
- Tailwind CSS

### 4.3 Admin Capabilities

- Manage expert accounts
- Moderate plant submissions
- Adjust confidence threshold
- Export verified training data
- Monitor system activity

---

## 5. AI Training and Model Management

### 5.1 Training Environment

**Stack**
- Python
- TensorFlow / Keras

**Execution**
- Manual training for initial model
- Hybrid retraining triggered after data validation

### 5.2 Training Data Source

- Expert-verified images stored in S3
- Metadata stored in DynamoDB

### 5.3 Model Deployment

- Trained model converted to TensorFlow Lite
- Model uploaded to S3
- App updates model via controlled release

---

## 6. Data Flow Summary

### High-confidence identification
- Camera → On-device TFLite inference → Result shown to user

### Low-confidence identification
- Camera → On-device TFLite → Safety warning
- Images uploaded to S3
- Metadata stored in DynamoDB
- Expert review via mobile app
- In-app notification sent to user
- Verified data queued for future retraining

---

## 7. Out-of-Scope Technologies

The following are intentionally excluded:
- Cloud-based AI inference services
- Real-time model retraining
- Medical or pharmaceutical databases
- Automated decision-making without expert validation

---

## 8. Architecture Design Notes

- Stack choices prioritize clarity over optimization
- Components can be mocked during early development
- Serverless services reduce setup friction
- Architecture supports gradual complexity growth

---

## 9. Relationship to PRD

This document complements the Product Requirements Document.
- PRD defines **what** the system must do
- Implementation Stack defines **how** it may be built

Any implementation must fully comply with the PRD requirements.

