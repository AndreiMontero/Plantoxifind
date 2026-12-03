# PlanToxiFind — User Manual
## Chapter 6: PlanToxiFind Admin Management Web Dashboard

---

### 6.1 Admin Login Screen

> **UI Callout Map:**
> * **① Admin Brand Logo & Title** — Centered brand mark with administrative portal label.
> * **② Admin Email Field** — Input field accepting authorized administrative email.
> * **③ Password Field** — Masked input field for administrative access key.
> * **④ "Sign In to Admin Portal" Button** — Full-width primary submit button.
> * **⑤ Security Advisory Note** — Notice stating that access is restricted to authorized personnel.

#### UI Elements & Description

**1. Admin Brand Logo & Title**
* The administrative branding header establishing secure system access.

**2. Admin Email Field**
* A text input field where administrators input their registered administrative email address.

**3. Password Field**
* A secure password field enforcing multi-character administrative credentials.

**4. "Sign In to Admin Portal" Button**
* An authentication trigger validating administrative privilege tokens against the backend server.

**5. Security Advisory Note**
* A regulatory notice cautioning against unauthorized access attempts and warning of IP logging.

---

### 6.2 Admin Navigation Sidebar

> **UI Callout Map:**
> * **① Brand Header** — PlanToxiFind logo and title at the top of the sidebar.
> * **② "Dashboard" Link** — Overview metrics and analytics home.
> * **③ "Analytics" Link** — Quantitative scan volume and species distribution charts.
> * **④ "User Management" Link** — Account oversight, role assignment, and suspension tools.
> * **⑤ "Expert Verification" Link** — Queue for evaluating professional botanist applications.
> * **⑥ "Reports" Link** — Moderation queue for flagged community posts and comments.
> * **⑦ "Plant Database" Link** — CRUD taxonomy catalog for toxic plants and clinical symptoms.
> * **⑧ "New Dataset" Link** — AI dataset management and model training tools.
> * **⑨ "Audit Logs" Link** — Immutable system events and moderation history.
> * **⑩ "Settings" Link** — System configuration and API credentials.
> * **⑪ Admin Profile & Log Out** — Current administrator email avatar and session logout trigger.

#### UI Elements & Description

**1. Brand Header**
* Fixed corporate header identifying the management console.

**2. "Dashboard" Link**
* Navigates to `/`, presenting high-level key performance indicators (KPIs) and operational counters.

**3. "Analytics" Link**
* Navigates to `/analytics` to inspect geographic scan frequency and dangerous plant hot zones in NCR.

**4. "User Management" Link**
* Navigates to `/users` to inspect user status, ban spammers, or promote users to administrative roles.

**5. "Expert Verification" Link**
* Navigates to `/verifications` to validate PRC licenses submitted by prospective experts.

**6. "Reports" Link**
* Navigates to `/reports` to adjudicate flagged posts or toxic misinformation.

**7. "Plant Database" Link**
* Navigates to `/plants` to manage the official repository of NCR flora, toxins, and first aid steps.

**8. "New Dataset" Link**
* Navigates to `/training` to review annotated plant images for machine learning model retraining.

**9. "Audit Logs" Link**
* Navigates to `/logs` to track timestamped administrative actions and system modifications.

**10. "Settings" Link**
* Navigates to `/settings` to manage security policies and backend endpoints.

**11. Admin Profile & Log Out**
* Displays the active administrator's email and provides a secure session termination button.

---

### 6.3 Plant Database Management (`/plants`)

> **UI Callout Map:**
> * **① Inventory Metric Cards** — Four stat counters (Total Species, Toxic Plants, Caution, Safe).
> * **② Plant Search Bar** — Input bar to filter table records by scientific or common name.
> * **③ Toxicity Filter Dropdown** — Filter restricting list by severity (All, Safe, Caution, Toxic).
> * **④ "+ Add New Plant" Button** — Primary action button opening the creation modal.
> * **⑤ Plant Data Table** — Tabular catalog displaying thumbnail, scientific name, common name, toxicity badge, and symptoms.
> * **⑥ Row Actions (View, Edit, Delete)** — Quick action icons to inspect, modify, or delete a plant record.

#### UI Elements & Description

**1. Inventory Metric Cards**
* Real-time counters showing the distribution of plant records classified across toxicity bands.

**2. Plant Search Bar**
* A live query input field that filters the database table by partial common or botanical spelling.

**3. Toxicity Filter Dropdown**
* A categorical filter allowing curators to isolate lethal specimens or non-toxic lookalikes.

**4. "+ Add New Plant" Button**
* An action trigger that opens the comprehensive plant creation modal dialog.

**5. Plant Data Table**
* The central botanical registry listing scientific taxonomy, regional Philippine names, and symptoms.

**6. Row Actions (View, Edit, Delete)**
* Contextual tools: View opens read-only details, Edit allows modifying clinical data, and Delete initiates deletion confirmation.

---

### 6.4 Add / Edit Plant Modal Workflow

```
+-----------------------------------+        +-----------------------------------+
|  Step 1: Taxonomy & Danger Level  | -----> |   Step 2: Symptoms & First Aid    |
|  (Scientific Name, Family, Level) |        |   (Clinical Symptoms, Antidotes)  |
+-----------------------------------+        +-----------------------------------+
```

> **UI Callout Map:**
> * **① Modal Title & Close Icon** — Header indicating "Add Plant" or "Edit [Plant Name]".
> * **② Scientific Name Field** — Mandatory binomial nomenclature input field (e.g., *Dieffenbachia seguine*).
> * **③ Common Names & Aliases** — Input accepting comma-separated local names (e.g., Dumbcane, Duminggo).
> * **④ Family Classification Field** — Botanical family taxon (e.g., *Araceae*).
> * **⑤ Toxicity Level Selector** — Radio/dropdown choice between Safe, Caution, and Toxic.
> * **⑥ Symptoms of Exposure Field** — Clinical manifestations following touch or ingestion.
> * **⑦ First Aid Protocols Field** — Standardized immediate medical and home-care actions.
> * **⑧ "Save Plant Record" Button** — Green submission button committing changes to Amazon DynamoDB.

#### UI Elements & Description

**1. Modal Title & Close Icon**
* Form header confirming operation context and allowing escape without saving.

**2. Scientific Name Field**
* An input field enforcing unique binomial nomenclature for global botanical accuracy.

**3. Common Names & Aliases**
* An input field capturing everyday English and Tagalog names recognized across NCR households.

**4. Family Classification Field**
* Categorical input assigning the plant to its broader botanical group.

**5. Toxicity Level Selector**
* A critical safety classification dictating which color-coded warning badge displays on mobile scanners.

**6. Symptoms of Exposure Field**
* A rich text container detailing physiological hazards, onset time, and target organs.

**7. First Aid Protocols Field**
* Actionable first-aid recommendations reviewed by medical/toxicological literature.

**8. "Save Plant Record" Button**
* Commits the new or updated botanical dataset to the cloud database.

---

### 6.5 Expert Verification Review (`/verifications`)

> **UI Callout Map:**
> * **① Pending Applicants Counter** — Header badge showing how many licenses await verification.
> * **② Applicant Profile Summary** — Name, email, profession, and date of application.
> * **③ PRC License ID Number** — Official registration number for verification against government databases.
> * **④ PRC ID Photo Preview** — Interactive image thumbnail with "Click to Expand" modal preview.
> * **⑤ "Approve Verification" Button** — Green button promoting the user to the Expert role.
> * **⑥ "Reject Verification" Button** — Red button opening the rejection reason prompt.

#### UI Elements & Description

**1. Pending Applicants Counter**
* A badge indicating how many submitted dossiers require administrative evaluation.

**2. Applicant Profile Summary**
* User metadata providing contact details and stated biological credentials.

**3. PRC License ID Number**
* The regulatory identifier used by administrators to query official professional licensure boards.

**4. PRC ID Photo Preview**
* A high-resolution document viewer to inspect the legitimacy, seal, and expiration date of the physical ID.

**5. "Approve Verification" Button**
* Grants immediate Verified Expert status to the applicant, unlocks the mobile Verification tab, and delivers a push notification.

**6. "Reject Verification" Button**
* Prompts the administrator for a mandatory rejection rationale (e.g., illegible photo, expired card) and notifies the applicant.

---

### 6.6 User Management & Suspensions (`/users`)

> **UI Callout Map:**
> * **① User Search & Role Filter** — Search bar and dropdown to filter by user role.
> * **② User Accounts Table** — List of all registered profiles, email addresses, and registration dates.
> * **③ Role Tag** — Purple for Admin, Green for Expert, Slate for Regular User.
> * **④ Status Badge** — Green "Active" or Red "Suspended".
> * **⑤ "Suspend Account" Action** — Modal trigger to enforce disciplinary suspension periods.

#### UI Elements & Description

**1. User Search & Role Filter**
* Tools to locate individual members by email handle or isolate expert accounts.

**2. User Accounts Table**
* Central directory of all accounts registered across both mobile and web clients.

**3. Role Tag**
* Distinct color-coded badge indicating permission levels and security privileges.

**4. Status Badge**
* An indicator reflecting whether the account is currently permitted to publish posts and log in.

**5. "Suspend Account" Action**
* A disciplinary workflow where administrators assign temporary bans, specify ban duration in days, and document violation reasons.
