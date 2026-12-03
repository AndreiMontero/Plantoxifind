# PlanToxiFind — User Manual
## Chapter 3: Mobile Application — Core Plant Identification & Safety

---

### 3.1 Main App Shell & Navigation Bar

> **UI Callout Map:**
> * **① Dashboard Tab** — Home icon on the far left.
> * **② Community Tab** — People / forum icon.
> * **③ Floating Camera Action Button (FAB)** — Elevated circular green button in the center.
> * **④ Verification Tab (Expert Only)** — Checkmark shield icon (visible only to verified experts).
> * **⑤ Profile Tab** — User profile avatar icon on the far right.

#### UI Elements & Description

**1. Dashboard Tab**
* A navigation button that directs the user to the central Home dashboard screen.

**2. Community Tab**
* A navigation button that opens the interactive public plant identification and discussion forum.

**3. Floating Camera Action Button (FAB)**
* An elevated primary button that launches the live camera viewfinder for instant AI plant classification.

**4. Verification Tab (Expert Mode Only)**
* A privileged tab icon displayed exclusively to approved botanical experts, leading directly to the community verification queue.

**5. Profile Tab**
* A navigation button that opens personal account configurations, history, saved plants, and support services.

---

### 3.2 Home Screen / Dashboard

> **UI Callout Map:**
> * **① User Greeting & Profile Avatar** — Top-left greeting ("Hello, [Name]") and quick profile shortcut.
> * **② Notification Bell Icon** — Top-right icon displaying unread notification count badge.
> * **③ Plant Encyclopedia Search Bar** — White card with magnifying glass icon and book icon.
> * **④ Hero AI Scanner Card** — Deep green gradient banner featuring "AI SCANNER" tag and scan button.
> * **⑤ Recent Scans Header & "Clear" Action** — Section header showing past scan records with clear history button.
> * **⑥ Recent Scan Thumbnail Cards** — Horizontal scrollable list of previously identified plants.

#### UI Elements & Description

**1. User Greeting & Profile Avatar**
* A personalized header displaying the user's name and avatar; tapping directs to the Profile Screen.

**2. Notification Bell Icon**
* An interactive badge button alerting the user to replies, comments, and verification verdicts on their submissions.

**3. Plant Encyclopedia Search Bar**
* A quick search bar that directs the user to the plant database filtered by their entered query.

**4. Hero AI Scanner Card**
* A prominent interactive banner that immediately triggers the camera scanner for real-time toxicity analysis.

**5. Recent Scans Header & "Clear" Action**
* A section header that manages local scan history, allowing the user to view or clear past scan logs.

**6. Recent Scan Thumbnail Cards**
* Clickable historical cards showing recently photographed plants, their identification labels, and toxicity ratings.

---

### 3.3 Live Plant Camera Scanner

> **UI Callout Map:**
> * **① Viewfinder Reticle Corners** — Framing guide lines indicating optimal plant positioning.
> * **② Flashlight / Torch Toggle** — Top-right button for low-light illumination.
> * **③ Camera Switch Button** — Icon to alternate between front and rear cameras.
> * **④ Gallery Image Picker** — Bottom-left icon to select a photo from device storage.
> * **⑤ Real-time Prediction Badge** — Floating lower pill displaying real-time detected species and toxicity status.
> * **⑥ Shutter / Lock-In Button** — Circular button to capture a high-resolution snapshot for complete analysis.

#### UI Elements & Description

**1. Viewfinder Reticle Corners**
* On-screen alignment guides that assist the user in centering leaves, flowers, or berries for accurate neural network inference.

**2. Flashlight / Torch Toggle**
* A button that enables or disables the device's hardware LED flash to improve visibility under shadows or indoor lighting.

**3. Camera Switch Button**
* A button that alternates the active camera lens between the rear-facing camera and front-facing camera.

**4. Gallery Image Picker**
* A file import button allowing users to identify plants from existing photos in their photo library.

**5. Real-time Prediction Badge**
* An interactive dynamic pill displaying the model's live classification, confidence score, and caution level; tapping locks in the scan.

**6. Shutter / Lock-In Button**
* A primary circular trigger that freezes the image frame and performs a high-confidence deep inference.

---

### 3.4 Scan Result & Toxicity Analysis Screen

> **UI Callout Map:**
> * **① Captured Plant Photo Banner** — High-resolution snapshot of the scanned specimen.
> * **② Toxicity Alert Banner** — Prominent color-coded warning (Red = Toxic, Amber = Caution, Green = Likely Safe).
> * **③ Common & Scientific Name** — Botanical identity of the identified specimen.
> * **④ Confidence Score Pill** — Metric indicating model certainty percentage.
> * **⑤ Toxic Parts Card** — Breakdown of dangerous plant components (e.g., Sap, Berries, Leaves).
> * **⑥ Symptoms of Exposure Card** — Medical symptoms resulting from touch or accidental ingestion.
> * **⑦ First Aid & Emergency Protocol** — Step-by-step immediate treatment steps prior to medical arrival.
> * **⑧ "Post for Expert Verification" Button** — Secondary action to request manual confirmation from certified experts.
> * **⑨ "Scan Another Plant" Button** — Bottom action button returning to the camera viewfinder.

#### UI Elements & Description

**1. Captured Plant Photo Banner**
* A high-resolution preview of the photographed specimen, supporting pinch-to-zoom for botanical comparison.

**2. Toxicity Alert Banner**
* A safety banner highlighting whether the identified plant is lethal, moderate risk, skin-irritant, or non-toxic.

**3. Common & Scientific Name**
* The formal botanical classification alongside recognized local Filipino and English common names.

**4. Confidence Score Pill**
* A statistical reliability indicator informing the user how confidently the on-device AI classified the image.

**5. Toxic Parts Card**
* An anatomical breakdown detailing which sections of the plant contain toxic alkaloids or calcium oxalate crystals.

**6. Symptoms of Exposure Card**
* A clinical list of immediate and delayed physiological symptoms (e.g., skin blistering, swelling, nausea, vomiting).

**7. First Aid & Emergency Protocol**
* Critical first-response procedures (e.g., flushing eyes/skin with water, avoiding induced vomiting) tailored to the specific plant toxin.

**8. "Post for Expert Verification" Button**
* A button that converts the scan result into a community post so certified botanists can review and confirm accuracy.

**9. "Scan Another Plant" Button**
* A navigation button that dismisses the result view and returns immediately to the active camera viewfinder.

---

### 3.5 Plant Encyclopedia & Search Screen

> **UI Callout Map:**
> * **① Search Input Field** — Search bar accepting common or botanical names.
> * **② Toxicity Filter Chips** — Horizontal row of selectable filter tags.
> * **③ Plant Summary Card** — Card showing plant thumbnail, names, and toxicity tag.
> * **④ Danger Level Indicator** — Color-coded badge (Red dangerous icon, Orange alert icon, Green safe icon).

#### UI Elements & Description

**1. Search Input Field**
* An interactive search bar allowing instant real-time filtering across the verified toxic plant repository.

**2. Toxicity Filter Chips**
* Filter buttons that restrict the plant list to specific risk profiles (All, Toxic, Caution, Safe).

**3. Plant Summary Card**
* A clickable container providing high-level information about a specific plant; tapping opens the full Plant Details Screen.

**4. Danger Level Indicator**
* A standardized safety icon and color tag indicating the severity of toxicity at a glance.

---

### 3.6 Plant Details Screen

> **UI Callout Map:**
> * **① Botanical Header & Family Tag** — Common name, italicized scientific name, and family grouping.
> * **② Toxicity Severity Card** — Full-width colored card detailing chemical toxins and severity.
> * **③ Botanical Description** — Detailed botanical morphology (leaf shape, growth habits, flowering).
> * **④ Toxic Characteristics & Parts** — Tabular breakdown of dangerous parts and chemical compounds.
> * **⑤ Poison Symptoms** — Comprehensive clinical signs of exposure.
> * **⑥ Emergency First Aid Guidelines** — Standardized medical first-response instructions.

#### UI Elements & Description

**1. Botanical Header & Family Tag**
* Displays the standard naming conventions, taxonomical family, and regional Philippine variations.

**2. Toxicity Severity Card**
* In-depth documentation regarding active chemical compounds (e.g., saponins, cardiac glycosides, oxalates).

**3. Botanical Description**
* Comprehensive physical descriptions aiding manual field verification of plant height, leaf structure, and stem texture.

**4. Toxic Characteristics & Parts**
* Explicit safety advisories identifying which plant anatomy carries lethal concentrations.

**5. Poison Symptoms**
* Clinical manifestations broken down by route of exposure (topical contact, ocular contact, or oral ingestion).

**6. Emergency First Aid Guidelines**
* Validated medical treatment guidelines and immediate first-aid intervention advice.
