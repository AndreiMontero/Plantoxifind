# PLANTOXIFIND USER MANUAL

---

## Table of Contents

1. Introduction
2. System Requirements
3. Installation
4. Mobile Application - Regular User
   - 4.1 Disclaimer Screen
   - 4.2 Log In Screen
   - 4.3 Sign Up Screen
   - 4.4 Email Verification Screen
   - 4.5 Forgot Password Screen
   - 4.6 Dashboard (Home) Screen
   - 4.7 AI Plant Scanner (Camera) Screen
   - 4.8 Scan Result Screen
   - 4.9 Plant Encyclopedia Screen
   - 4.10 Plant Detail Screen
   - 4.11 Community Feed Screen
   - 4.12 Create Post Screen
   - 4.13 Post Details Screen
   - 4.14 Notifications Screen
   - 4.15 Profile Screen
   - 4.16 Edit Profile Screen
   - 4.17 Settings Screen
   - 4.18 Help and Support Screen
   - 4.19 Bottom Navigation Bar
5. Mobile Application - Expert User
   - 5.1 Apply for Expert Verification
   - 5.2 Expert Verification Tab
6. Admin Panel (Web Dashboard)
   - 6.1 Admin Login
   - 6.2 Dashboard Overview
   - 6.3 Analytics
   - 6.4 User Management
   - 6.5 Expert Verification
   - 6.6 Reports and Moderation
   - 6.7 Plant Database Management
   - 6.8 New Dataset (Training Queue)
   - 6.9 Audit Logs
   - 6.10 System Settings

---
## 1. Introduction

PlanToxiFind is an educational and safety-focused mobile application designed to help users identify potentially toxic plants found in the National Capital Region (NCR) of the Philippines. The system combines on-device AI identification using a TensorFlow Lite model with an expert-in-the-loop verification process for uncertain cases.

**Important Disclaimer:** PlanToxiFind is designed for educational purposes only. The plant identification and toxicity information provided by this app should not be considered medical or professional advice. Results may not always be accurate. Please consult qualified professionals (e.g., doctors, botanists, or toxicologists) before making any decisions related to plant toxicity or health concerns.

---

## 2. System Requirements

### Mobile App (Android)
- Android 7.0 (Nougat) or higher
- Minimum 2 GB RAM
- Camera access for plant scanning
- Internet connection for community features, plant database enrichment, and expert reviews
- Plant scanning works offline using the on-device AI model

### Mobile App (PWA / Web)
- Google Chrome, Microsoft Edge, or Safari (latest version)
- Camera access for plant scanning (requires HTTPS)

### Admin Panel (Web)
- Modern web browser (Chrome, Edge, Firefox, or Safari)
- Internet connection required
- Admin credentials provided by the system administrator

---

## 3. Installation

### Android APK Installation
1. Download the PlantToxiFind-release.apk file to your Android device.
2. Open the file. If prompted, enable Install from Unknown Sources in your device settings.
3. Tap Install and wait for the installation to complete.
4. Tap Open to launch the application.

### PWA (Progressive Web App)
1. Open your web browser and navigate to the PlanToxiFind web URL.
2. When prompted, tap Add to Home Screen or click the install icon in the address bar.
3. The app will be installed as a shortcut on your home screen.

---

## 4. Mobile Application - Regular User

---

### 4.1 Disclaimer Screen

**Description:**
Upon launching PlanToxiFind, a mandatory disclaimer dialog is displayed. This informs the user that:
- The app is for educational purposes only.
- Results may not always be accurate.
- Users should consult qualified professionals before making decisions related to plant toxicity.
- By continuing, the user agrees to the Terms of Service and Privacy Policy.

**Elements:**

**1. Disclaimer Title**
- Displays the title "Disclaimer" with an info icon.
- Indicates the importance of the message before the user proceeds.

**2. Disclaimer Body Text**
- Contains the full educational-use-only notice.
- Explains that identification and toxicity information should not be considered medical advice and that results may not always be accurate.

**3. "I Understand and Agree" Button**
- A green button that dismisses the dialog and allows the user to proceed to the app.
- The user must tap this to access the main features. The dialog cannot be dismissed by tapping outside of it.

---

### 4.2 Log In Screen

**Elements:**

**1. App Logo**
- The PlanToxiFind logo displayed inside a circular green-tinted container at the top of the screen.
- Visually identifies the application brand.

**2. Email Field**
- A text input field with an email icon, for entering the user's registered email address.
- Accepts email format input. Required for authentication.

**3. Password Field**
- A text input field with a lock icon, for entering the user's password.
- Text is obscured by default for security.

**4. Password Visibility Toggle**
- An eye icon button inside the password field.
- Tap to toggle between showing and hiding the password characters.

**5. "Forgot Password?" Link**
- A green text link aligned to the right below the password field.
- Navigates the user to the Forgot Password screen to reset their password.

**6. "Log In" Button**
- A green filled button that submits the login credentials.
- Displays a loading spinner while authentication is in progress. Disabled while loading.

**7. "Don't have an account? Sign Up" Link**
- A text link at the bottom of the screen.
- Navigates the user to the Sign Up screen to create a new account.

---

### 4.3 Sign Up Screen

**Elements:**

**1. Sign Up Icon**
- A person-add icon displayed inside a green circular container.
- Visually represents the account creation action.

**2. Full Name Field**
- A text input field with a person icon, for entering the user's full name.
- Required for account creation. This name is displayed in the app.

**3. Email Field**
- A text input field with an email icon, for entering the user's email address.
- Must be a valid email format. A verification code will be sent to this address.

**4. Password Field**
- A text input field with a lock icon, for creating a password.
- Text is obscured by default.

**5. Password Visibility Toggle**
- An eye icon button inside the password field.
- Tap to toggle between showing and hiding the password characters.

**6. Terms Agreement Checkbox**
- A circular toggle next to the text "I have read and agree to the Terms of Service and Privacy Policy."
- The Terms of Service and Privacy Policy are clickable links that open the full legal text for review.
- Must be checked before the account can be created. If the user taps Sign Up without checking, the Terms screen is shown first.

**7. "Sign Up" Button**
- A green filled button that submits the registration details.
- Displays a loading spinner while registration is in progress. Requires the Terms checkbox to be checked.

**8. "Already have an account? Log In" Link**
- A text link at the bottom of the screen.
- Navigates the user back to the Log In screen.
---

### 4.4 Email Verification Screen

**Elements:**

**1. Verification Title and Instructions**
- Displays "Verify Email" as the heading with instructional text explaining that a verification code was sent to the registered email address.
- Guides the user on what action to take after signing up.

**2. Verification Code Input Field**
- A text input field for entering the 6-digit verification code received via email.
- Accepts numerical input only.

**3. "Verify" Button**
- A green filled button that submits the verification code.
- On successful verification, the user is logged in automatically and navigated to the Dashboard.

**4. "Resend Code" Link**
- A text link that resends the verification code to the registered email.
- Useful if the original code was not received or has expired.

---

### 4.5 Forgot Password Screen

**Description:**
If a user forgets their password, they can request a password reset code by entering their registered email address.

**Elements:**

**1. Email Field**
- A text input field for entering the registered email address.
- The system sends a password reset verification code to this email.

**2. "Send Reset Code" Button**
- Submits the request and sends a reset code to the provided email.
- Upon success, the user is navigated to the Reset Password screen where they enter the code and a new password.

---

### 4.6 Dashboard (Home) Screen

**Elements:**

**1. Greeting Header**
- Displays a time-based greeting (Good Morning / Good Afternoon / Good Evening / Good Night) followed by the user's name in green.
- Personalizes the dashboard experience for the logged-in user.

**2. Notification Bell**
- A bell icon button in the top-right corner.
- Tap to open the Notifications screen. A red badge with a number appears when there are unread notifications.

**3. Profile Avatar**
- A circular avatar in the top-right corner showing the user's profile photo or their first initial.
- Tap to navigate directly to the Profile tab.

**4. Search Bar**
- A tappable search bar with the text "Search for plants..." and a book icon.
- Tap to open the Plant Encyclopedia screen, where the user can search the plant database.

**5. AI Scanner Hero Card**
- A large green card with the text "Identify Toxic Plants" and the subtitle "Instant safety check for pets and kids." A white circular scan icon is displayed on the right side. The badge "AI SCANNER" appears in the top-left corner.
- Tap this card to open the Camera/Scanner screen. This is the primary action for scanning a plant.

**6. Recent Scans Section**
- A horizontally scrollable list of recently scanned plants, showing plant name, confidence percentage, and a thumbnail image.
- Tap any scan card to view the full result details. A "Clear" button is available to delete all scan history.

**7. Bottom Navigation Bar**
- A floating rounded navigation bar at the bottom of the screen with icons for: Home, Community, Scan (center green circle), and Profile. (Expert users also see a "Verify" tab.)
- Provides quick access to the main sections of the app. The Scan button in the center opens the Camera screen.

---

### 4.7 AI Plant Scanner (Camera) Screen

**Elements:**

**1. Live Camera Preview**
- The main area showing the real-time camera feed.
- Point your camera at a plant to begin real-time AI scanning. The AI model processes frames continuously.

**2. Scanning Focus Frame**
- A scanning animation/crosshair overlay on the camera preview.
- Indicates the active scanning area. Center the plant within this frame for best results.

**3. Live Scan Result Overlay**
- A panel at the bottom of the camera preview showing:
  - Detected Plant Name (scientific name)
  - Common Name (fetched from the database)
  - Confidence Percentage (how confident the AI is in its identification)
  - Danger Level Indicator (color-coded: green = safe, yellow = caution, red = toxic)
- Updates in real-time as the camera processes each frame.

**4. Capture Button**
- A large circular button at the bottom center of the screen.
- Tap to capture the current frame and navigate to the Result Screen for a detailed analysis using the on-device EfficientNet-B0 TFLite model.

**5. Gallery Button**
- A button (bottom-left) that opens the device's image gallery.
- Allows the user to select a previously saved photo of a plant for identification instead of using the live camera.

**6. Flash Toggle**
- A button in the top controls area to toggle the device flashlight.
- Useful for scanning plants in low-light conditions. Toggles between on and off.

**7. Camera Switch Button**
- A button to switch between the front and back camera.
- Switches the active camera lens. The back camera is selected by default for plant scanning.

**8. Back Button**
- An arrow button in the top-left corner.
- Returns the user to the previous screen (Dashboard).
---

### 4.8 Scan Result Screen

**Elements:**

**1. Plant Image**
- The captured or selected image displayed at the top of the screen.
- Shows the photo that was analyzed by the AI model.

**2. Plant Common Name**
- The primary name of the identified plant displayed as a large heading.
- If the plant is unknown, it displays "Unknown Plant."

**3. Scientific Name**
- The Latin/scientific name displayed below the common name.
- Derived from the AI model's classification label.

**4. Confidence Badge**
- A colored badge showing the confidence percentage of the AI identification.
- Green for high confidence, yellow for moderate, red for low confidence.

**5. Danger Level Badge**
- A colored indicator showing the toxicity level of the plant (Safe, Caution, or Toxic).
- Green for safe plants, yellow/orange for caution, red for toxic plants.

**6. Safety Warning Banner** (appears for Toxic, Caution, or Unknown plants)
- A colored warning card with safety precautions.
- Toxic plants: Red banner with precautions such as "Do not touch," "Keep away from children and pets," and "Seek medical attention if ingested."
- Unknown plants: Orange/yellow banner warning that the species could not be identified and should be treated as potentially harmful.
- Safe plants: No warning banner is shown.

**7. Plant Information Section**
- Detailed information cards showing:
  - Description: General information about the plant.
  - Toxicity Information: Details about which parts are toxic and symptoms of exposure.
  - Edibility Status: Whether the plant is edible, conditionally edible, or toxic.
  - Medicinal Uses: Known medicinal properties (general/first-aid only, no dosage instructions).
  - First Aid: Emergency steps if exposure or ingestion occurs.

**8. Reference Images**
- A horizontal gallery of reference images from the plant database.
- Helps the user visually confirm whether the AI identification matches their plant.

**9. Scan Feedback Card** (appears for identified plants only, not for unknowns)
- A card asking "Does this match your plant?" with Correct/Wrong buttons.
- Allows the user to confirm or reject the AI identification to help improve the model.

**10. Back / "Back to Dashboard" Button**
- Navigation buttons to return to the Dashboard.
- The back arrow in the top-left returns to the previous screen. The "Back to Dashboard" button at the bottom navigates directly to the home screen.

---

### 4.9 Plant Encyclopedia Screen

**Elements:**

**1. Search Bar**
- A text input field at the top of the screen for searching plants by name (common or scientific).
- Filters the plant list in real-time as the user types. Minimum 2 characters required.

**2. Filter Chips**
- Horizontal scrollable filter buttons (All, Toxic, Safe, Caution, Edible, Medicinal).
- Tap a chip to filter the plant list by danger level or category. The active filter is highlighted.

**3. Plant Cards**
- A scrollable list/grid of plant entries. Each card displays:
  - Thumbnail Image: A reference image of the plant.
  - Common Name: The primary common name.
  - Scientific Name: The Latin/scientific name.
  - Danger Level Badge: Color-coded (green for Safe, yellow for Caution, red for Toxic).
- Tap a card to open the Plant Detail Screen.

**4. Pull-to-Refresh**
- Pull down on the plant list to refresh the data from the server.
- Reloads the plant database with the latest entries.

**5. Back Button**
- Returns the user to the Dashboard.

---

### 4.10 Plant Detail Screen

**Elements:**

**1. Plant Reference Image**
- A large image of the plant displayed at the top of the screen.
- Shows the primary reference image from the plant database.

**2. Common Name and Scientific Name**
- The plant's primary common name as a heading, with the scientific name below.
- Synonyms or alternative common names are shown as tags if available.

**3. Danger Level Badge**
- A colored badge indicating the toxicity level (Safe, Caution, or Toxic).
- Provides a quick visual safety assessment.

**4. Plant Information Sections**
- Expandable cards with detailed information:
  - Description: General information about the plant's appearance, habitat, and distribution.
  - Toxicity Information: Specific details about toxic parts and symptoms.
  - Edibility Status: Whether the plant is safe to eat, conditionally edible, or toxic.
  - Medicinal Uses: Known medicinal properties (educational, no treatment instructions).
  - First Aid: Emergency response steps.

**5. Share Button**
- A button to share the plant information externally.
- Shares a text summary of the plant details via the device's share sheet.

**6. Back Button**
- Returns the user to the Plant Encyclopedia.

---

### 4.11 Community Feed Screen

**Elements:**

**1. Screen Title**
- "Community" displayed at the top of the screen.
- Identifies the current section.

**2. Search Icon**
- A search button in the top-right corner.
- Tap to open the search bar, which allows searching for posts by title/content or users by name.

**3. Tab Bar**
- Two tabs: "Ask Community" and "Share Tips."
- Ask Community: Shows question-type posts where users ask for help identifying plants or seek advice.
- Share Tips: Shows educational posts where users share plant-related knowledge, tips, and experiences.

**4. Create Post Button (FAB)**
- A floating action button (green "+" icon) for creating a new post.
- Tap to open the Create Post screen. Users must be logged in to create posts.

**5. Post Cards**
- A vertically scrollable list of community posts. Each card includes:
  - Author Avatar: Profile photo or initial of the post author.
  - Author Name: The display name of the poster. Tappable to view their public profile.
  - Post Timestamp: Time ago indicator (e.g., "2h ago").
  - Post Title: The title/subject of the post.
  - Post Image: A thumbnail preview of the attached image (if any).
  - Like Count: Number of likes. Tap the heart icon to like/unlike the post.
  - Comment Count: Number of comments on the post.
  - Endorsement Count: Number of expert endorsements (shown if the post has expert votes).

**6. Like Button**
- A heart icon on each post card.
- Tap to like or unlike the post. Requires login.

**7. Post Status Badge**
- Tags that indicate the post's status:
  - "Candidate": The post has received enough endorsements to be promoted for expert verification.
  - "Verified": The post has been verified by an expert.

**8. Infinite Scroll**
- Automatically loads more posts as the user scrolls down.
- Fetches the next page of posts via pagination.