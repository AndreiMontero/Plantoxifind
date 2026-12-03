# PlanToxiFind — User Manual
## Chapter 1: System Overview & Requirements

---

### 1.1 Introduction

**PlanToxiFind** is an AI-powered botanical identification and safety advisory system specifically tailored for identifying potentially toxic and poisonous plants found in the Philippines, with a specialized focus on the National Capital Region (NCR). The system bridges on-device machine learning with domain-expert community verification to protect citizens, pet owners, parents, and outdoor enthusiasts from accidental toxic plant exposure.

The platform consists of two primary portals:
1. **PlanToxiFind Mobile Application (Flutter):** Available as an Android application (APK) and Progressive Web App (PWA). It features real-time plant scanning, offline identification fallback, botanical catalog browsing, emergency first-aid protocols, and an interactive community forum.
2. **PlanToxiFind Admin Management Dashboard (Next.js):** A desktop-optimized web control panel for administrators and scientific verifiers to manage toxic plant taxonomies, moderate community submissions, process expert verification credentials, and inspect system audit logs.

---

### 1.2 System Architecture & User Roles

The system recognizes three distinct operational tiers:

| Role | Interface | Primary Responsibilities & Capabilities |
| :--- | :--- | :--- |
| **Regular User** | Mobile App (Android / PWA) | Scan plants via camera or gallery, view toxicity levels and first aid treatments, bookmark plants, browse the encyclopedia, post plant questions to the community, and apply for Expert status. |
| **Verified Expert** | Mobile App (Expert Mode) | All Regular User features, plus a dedicated **Verification Queue Tab** to validate or correct botanical classifications submitted by community members, and a verified expert badge on all public interactions. |
| **Administrator** | Web Admin Dashboard | Full administrative control: CRUD operations on plant taxonomy and symptoms, approving/rejecting expert license submissions, user ban/suspension enforcement, content moderation, and analytics review. |

---

### 1.3 System Requirements

#### Mobile Application Client
* **Android OS:** Android 8.0 (Oreo / API Level 26) or higher.
* **Camera:** 8.0 MP autofocus camera or higher with flashlight support.
* **Storage Space:** Minimum 150 MB free disk space (to house the offline TensorFlow Lite model bundle and cached catalog assets).
* **RAM:** Minimum 2 GB RAM (3 GB+ recommended for real-time inference).
* **Network Connectivity:** Cellular data (4G/5G) or Wi-Fi for community interactions, account sync, and expert validation. *Note: Plant image classification works fully offline via on-device TFLite.*
* **PWA Browser Support:** Google Chrome (v100+), Mozilla Firefox (v100+), Safari (iOS 15.4+).

#### Admin Web Dashboard
* **Display Resolution:** Optimized for 1366 × 768 or higher (1920 × 1080 recommended).
* **Browsers:** Modern Chromium-based browsers (Google Chrome, Microsoft Edge, Brave) or Mozilla Firefox.
* **Network:** Stable broadband Internet connection (minimum 5 Mbps download/upload).

---

### 1.4 Installation & Setup Guide

#### A. Installing the Mobile Android Application (.apk)
1. Download the latest `PlantToxiFind-release.apk` installation package from the designated distribution link or project repository.
2. Open the downloaded `.apk` file on your Android mobile device.
3. If prompted by Android security (*"Install unknown apps"*), navigate to your browser/file manager settings and enable **"Allow from this source"**.
4. Tap **Install** and wait for the process to complete.
5. Tap **Open** to launch PlanToxiFind.

#### B. Accessing the Progressive Web Application (PWA)
1. Launch Google Chrome or Safari on your mobile browser.
2. Navigate to the deployed web client URL (`https://plantoxifind-app.vercel.app`).
3. Tap the browser options menu (three dots in Chrome or Share icon in Safari) and select **"Add to Home screen"** or **"Install PlanToxiFind"**.
4. The application icon will appear on your device's home screen with standalone app privileges.

#### C. Accessing the Admin Web Dashboard
1. Open a desktop web browser.
2. Navigate to the administrative portal URL (`https://plantoxifind-admin.vercel.app`).
3. Ensure authorized administrative credentials have been provisioned in the backend database.
