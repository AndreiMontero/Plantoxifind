# PlanToxiFind — User Manual
## Chapter 5: Mobile Application — Profile, History & Expert Verification Workflows

---

### 5.1 Profile & Settings Screen

> **UI Callout Map:**
> * **① User Avatar & Initials** — Large circular avatar image or initial monogram.
> * **② Member Name & Email** — User display name and registered email address.
> * **③ Expert Status Badge** — Green verified badge indicating accredited botanical status.
> * **④ "Apply as Expert" Banner** — Promotional card inviting certified botanists/agronomists to apply.
> * **⑤ Menu Options List** — Navigational rows for Edit Profile, Scan History, Bookmarks, and Settings.
> * **⑥ Log Out Button** — Red action button at the bottom of the list.

#### UI Elements & Description

**1. User Avatar & Initials**
* A circular portrait representing the user; tapping allows uploading a personal profile photo.

**2. Member Name & Email**
* Account identification details confirming the currently authenticated session.

**3. Expert Status Badge**
* An official badge awarded only to users whose professional licenses (e.g., PRC ID) have been verified.

**4. "Apply as Expert" Banner**
* A call-to-action banner visible to regular users, leading directly to the license submission form.

**5. Menu Options List**
* Interactive navigation list providing access to personal historical data, saved resources, and application preferences.

**6. Log Out Button**
* A secure termination button that clears active session tokens and returns the app to the unauthenticated state.

---

### 5.2 Edit Profile Screen

> **UI Callout Map:**
> * **① Change Photo Icon** — Camera overlay icon on top of the avatar circle.
> * **② Full Name Field** — Input field pre-filled with current display name.
> * **③ Biography / Credentials Box** — Multi-line text field for personal or professional summary.
> * **④ Save Changes Button** — Solid green button at the bottom of the form.

#### UI Elements & Description

**1. Change Photo Icon**
* An overlay button that activates the device gallery to upload a new profile picture.

**2. Full Name Field**
* An editable text field allowing members to revise how their name appears across public posts.

**3. Biography / Credentials Box**
* A text area where users or botanists can outline their botanical interest, field of study, or institutional affiliation.

**4. Save Changes Button**
* An update button that synchronizes modifications with the PlanToxiFind user database.

---

### 5.3 Scan History Screen

> **UI Callout Map:**
> * **① Screen Header & Clear All Icon** — Top navigation bar with a trash can icon to wipe all records.
> * **② Historical Scan Card** — Row displaying the plant thumbnail, common name, and date/time scanned.
> * **③ Toxicity Level Tag** — Color-coded badge (Toxic, Caution, Safe) reflecting past scan outcome.
> * **④ Remove Record Action** — Individual swipe-to-delete or remove button for a specific entry.

#### UI Elements & Description

**1. Screen Header & Clear All Icon**
* Header bar equipped with a batch deletion control to clear all cached scans from device memory.

**2. Historical Scan Card**
* A clickable record container that reloads the comprehensive Scan Result Screen for that historical specimen.

**3. Toxicity Level Tag**
* Visual indicator showing the threat level evaluated during that specific scanning session.

**4. Remove Record Action**
* A granular deletion action allowing users to curate their historical list without erasing all scans.

---

### 5.4 Notifications Screen

> **UI Callout Map:**
> * **① "Mark All as Read" Button** — Top-right checkmark button to dismiss unread indicators.
> * **② Notification List Item** — Card showing notification icon, descriptive text, and relative timestamp (e.g., "5m ago").
> * **③ Category Icon** — Color-coded icon (Message bubble for replies, Shield for expert confirmations).

#### UI Elements & Description

**1. "Mark All as Read" Button**
* A bulk action control that resets all unread badge counters across the app.

**2. Notification List Item**
* A clickable alert card that directs the user directly to the relevant thread, post, or result.

**3. Category Icon**
* Graphic icons categorizing the event type (social interaction, verification milestone, or security alert).

---

### 5.5 Expert Verification Application Flow

```
+-----------------------------------+        +-----------------------------------+
|  Step 1: Fill Credentials & ID    | -----> |   Step 2: Admin Review & Status   |
|  (PRC ID, Profession, ID Photo)   |        |   (Confirmation Modal 24-48 hrs)  |
+-----------------------------------+        +-----------------------------------+
```

> **Application Form Callout Map:**
> * **① Profession Dropdown Selector** — Selection menu for professional licensing category.
> * **② PRC ID Number Field** — Numerical input field for official license number.
> * **③ ID Card Photo Upload Box** — Upload container for front-facing photo of official license.
> * **④ Professional Consent Checkbox** — Mandatory declaration of ethical botanical advisory.
> * **⑤ "Submit Application" Button** — Action button that transmits documents to the admin portal.
>
> **Confirmation Dialog Callout Map:**
> * **⑥ Submission Confirmation Modal** — Alert dialog confirming safe receipt of documents.
> * **⑦ Dismissal Button** — Acknowledgment button returning user to their profile.

#### UI Elements & Description

**1. Profession Dropdown Selector**
* A standardized selection menu categorizing the applicant's biological discipline (e.g., Botanist, Pharmacologist, Agronomist).

**2. PRC ID Number Field**
* An input field capturing the Philippine Professional Regulation Commission (PRC) registration number for database validation.

**3. ID Card Photo Upload Box**
* A document capture zone requiring a clear, legible photograph of the physical government identification card.

**4. Professional Consent Checkbox**
* A legal attestation confirming that the applicant consents to verification against public professional registries.

**5. "Submit Application" Button**
* A button that bundles the applicant's credentials and queues them in the Web Admin review dashboard.

**6. Submission Confirmation Modal**
* An informational advisory detailing expected verification turnaround times (typically 24 to 48 hours).

**7. Dismissal Button**
* Closes the confirmation dialog and redirects the user back to the application dashboard.

---

### 5.6 Expert Verification Queue Screen (Expert Mode Only)

> **UI Callout Map:**
> * **① Verification Queue Tab Bar** — Shield icon tab in the bottom navigation.
> * **② Pending Submission Card** — Card displaying user inquiry, plant image, and suspected identification.
> * **③ "Confirm Plant" Button** — Green button validating that the user's plant identification is 100% accurate.
> * **④ "Suggest Correction" Button** — Orange button to supply the correct scientific name and toxicity rating.
> * **⑤ "Unclear Photo" Button** — Action button flagging the image as having insufficient botanical detail.

#### UI Elements & Description

**1. Verification Queue Tab Bar**
* A dedicated workspace tab unlocked only for authenticated, approved expert accounts.

**2. Pending Submission Card**
* A review container presenting the specimen photograph alongside the user's observational notes.

**3. "Confirm Plant" Button**
* An affirmation action that stamps the post with the "VERIFIED SAFE" or "VERIFIED TOXIC" badge and awards expert verification credentials.

**4. "Suggest Correction" Button**
* A reclassification workflow where the specialist selects the correct taxon from the encyclopedia and records clinical advice.

**5. "Unclear Photo" Button**
* A triage action requesting the user submit additional close-ups of leaf veins, stems, or flowers for conclusive diagnosis.
