# PlanToxiFind Product Requirements Document

## 1. Overview

### 1.1 Product Name
PlanToxiFind

### 1.2 Product Type
Mobile application for toxic plant identification with expert-assisted validation

### 1.3 Purpose
PlanToxiFind is an educational and safety-focused mobile application designed to help users identify potentially toxic plants found in the National Capital Region (NCR) of the Philippines. The system prioritizes user safety by combining on-device AI identification with expert verification when confidence is low. It is not intended for medical diagnosis or treatment.

### 1.4 Problem Statement
Many people cannot reliably distinguish toxic plants from non-toxic ones, especially in urban and semi-urban environments. Misidentification can lead to accidental poisoning, skin irritation, or unsafe consumption. Existing plant identification tools often require constant internet access, lack region-specific data, or provide confident results without sufficient safety validation.

PlanToxiFind addresses this gap by providing offline-first plant identification, strong safety warnings, and a human-in-the-loop expert review process.

---

## 2. Goals and Success Criteria

### 2.1 Primary Goal
Provide safety-focused toxic plant identification with acceptable accuracy while preventing harmful misidentification.

### 2.2 Secondary Goals
- Educate users about toxic, edible, and medicinal plants without providing medical treatment instructions
- Enable expert participation to validate uncertain cases
- Continuously improve the AI model through verified expert data

### 2.3 Success Metrics
- Identification accuracy on the supported NCR dataset
- Level of expert participation and verification throughput
- Educational value measured through content completeness and clarity

---

## 3. Target Users

**Language Support (MVP):** English only

### 3.1 Regular Users
General public users who scan plants for educational and safety awareness purposes.

Capabilities:
- Scan plants using the camera
- View identification results and safety warnings
- Submit unknown plants for expert review
- View verified expert results

Restrictions:
- Cannot comment or interact in the forum
- Cannot influence model training directly

### 3.2 Experts
Verified professionals such as botanists or plant specialists who use the same mobile application.

Capabilities:
- Review submitted unknown plants
- Provide verified plant identification and toxicity classification
- Add educational notes

Restrictions:
- No direct access to backend administration

### 3.3 Admin
System administrators responsible for moderation and system maintenance.

Capabilities:
- Manage expert accounts
- Moderate submissions
- Curate datasets
- Initiate model retraining

Interface:
- Web-based admin dashboard only

---

## 4. Scope

### 4.1 In Scope
- Identification of toxic, edible, and medicinal plants limited to NCR
- Offline-first AI inference using on-device model
- Expert review for low-confidence identifications
- Educational plant information
- Safety warnings and first-aid guidance only when appropriate

### 4.2 Out of Scope
- Medical diagnosis or treatment instructions
- Medicinal preparation methods for illnesses
- Automated cloud-based plant identification
- Support for plants outside NCR

---

## 5. Functional Requirements

**Expert Review Timing:** There is no guaranteed response time for expert reviews; reviews occur based on expert availability

### 5.1 Plant Scanning and Identification
- The app shall allow users to capture plant images using the device camera
- The app shall perform plant identification on-device using a TensorFlow Lite model
- The app shall compute a confidence score for each identification
- The confidence threshold shall be configurable by the admin for tuning during testing

### 5.2 Confidence-Based Behavior

#### High Confidence Case
- If confidence meets or exceeds the defined threshold:
  - The app shall display the plant name
  - The app shall display toxicity classification
  - The app shall display safety warnings
  - The app shall display educational information

#### Low Confidence Case
- If confidence is below the threshold:
  - The app shall not display a definitive plant identification
  - The app shall display a strong safety warning
  - The app shall prompt the user to submit the plant for expert review

### 5.3 Consensus Engine (Expert Review System)
- **Submission:** Users submit unknown plants to the Community Feed (stored locally/mocked initially, synced to AWS later).
- **Community Consensus:**
  - Experts can view submissions and provide identification comments.
  - Experts can "Endorse" (Agree with) other experts' comments.
  - When a comment reaches a defined threshold (e.g., 3 endorsements), the post promotes to **"Candidate"** status.
- **Verification (The Gatekeeper):**
  - Candidates appear in the **Verification Tab** for final expert review.
  - Experts "Approve" (move to Training Batch) or "Reject" (return to Community) these candidates.
- **Training Batch:**
  - Approved candidates are queued for the AI Model Retraining dataset.
  - Users can track the growth of this dataset in their Profile.
- **Notifications:** The app shall notify users when their submission advances through these stages.

### 5.4 Forum and Interaction Rules
- Regular users shall have read-only access to expert-reviewed content
- Only experts may add comments or verification
- Only expert-verified data may be used for model training

### 5.5 Educational Content
- The app shall display:
  - Toxicity information
  - Edibility status
  - Medicinal classification
- For medicinal plants:
  - The app may show general or first-aid related guidance
  - The app shall not display preparation or dosage instructions for illness treatment

---

## 6. AI and Machine Learning Requirements

### 6.1 Model
- Architecture: EfficientNet-B0
- Deployment: TensorFlow Lite
- Inference location: On-device only

### 6.2 Training Strategy
- Initial model training shall be manual
- Verified expert data shall be collected automatically
- Retraining shall be hybrid: automated data preparation with manual training execution

### 6.3 Learning Boundaries
- Cloud services shall not perform automated inference
- Expert verification shall be the only authority for low-confidence cases
- Model updates shall not occur in real time

---

## 7. Backend and System Architecture

### 7.1 Architecture Style
Fully serverless AWS architecture

### 7.2 Backend Services
- AWS Lambda for backend logic
- API Gateway for REST APIs
- DynamoDB for structured data
- S3 for image storage and model files
- AWS Cognito for authentication

### 7.3 Backend Responsibilities
- Store plant data and metadata
- Manage expert review queues
- Handle user authentication
- Store verified training data

---

## 8. Non-Functional Requirements

### 8.1 Performance
- On-device inference must complete within acceptable mobile latency
- Backend APIs must respond within standard mobile application tolerances

### 8.2 Reliability
- Core identification must function without internet access
- Data submission must queue safely when offline

### 8.3 Security
- User authentication must use secure token-based mechanisms
- Uploaded images must be securely stored

### 8.4 Privacy
- Images shall only be uploaded with user consent
- No unnecessary personal data shall be collected

### 8.5 Scalability
- Backend must scale automatically with user load

---

## 9. Risks and Mitigations

| Risk | Mitigation |
|-----|-----------|
Model misclassification | Confidence threshold and expert review |
Limited dataset | NCR-only scope and gradual expansion |
Expert availability | Admin-managed expert onboarding |
User overreliance | Strong disclaimers and warnings |

---

## 10. Legal and Ethical Considerations

- The application is for educational and safety awareness purposes only
- It does not replace medical or professional advice
- Users are warned against consuming or using plants based solely on app results

---

## 11. Assumptions and Constraints

- Plant coverage is limited to NCR
- Accuracy is acceptable but not perfect
- Expert participation is required for system improvement
- Cloud inference is intentionally excluded

---

## 12. Future Considerations

- Expansion to additional regions
- Dataset growth through verified submissions
- Optional notification system for expert-reviewed results
- UI enhancements for educational storytelling

