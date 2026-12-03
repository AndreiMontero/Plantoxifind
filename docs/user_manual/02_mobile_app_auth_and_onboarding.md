# PlanToxiFind — User Manual
## Chapter 2: Mobile Application — Authentication & Onboarding

---

### 2.1 First-Time Launch Disclaimer Dialog

> **UI Callout Map:**
> * **① Info Icon & Title Header** — Top header of the disclaimer card.
> * **② Educational Disclaimer Body** — Middle scrollable advisory text explaining identification limitations.
> * **③ "I Understand & Agree" Button** — Full-width button at the bottom of the dialog.

#### UI Elements & Description

**1. Info Icon & Title Header**
* A prominent advisory header indicating that the application provides educational assistance and not certified medical or toxicological diagnosis.

**2. Educational Disclaimer Body**
* A descriptive scrollable message informing the user that while PlanToxiFind uses trained deep learning models, environmental variations (lighting, partial leaves) can cause misclassification; users must always consult medical professionals or poison control centers in life-threatening scenarios.

**3. "I Understand & Agree" Button**
* A primary action button that dismisses the disclaimer modal and records the user's acknowledgment on the device, allowing access to the application interface.

---

### 2.2 Log In Screen

> **UI Callout Map:**
> * **① PlanToxiFind Brand Logo** — Circular logo centered at the top of the form.
> * **② Welcome Header & Subtitle** — Greeting text ("Welcome Back") and contextual prompt.
> * **③ Email Address Field** — Text input field with an envelope prefix icon.
> * **④ Password Field & Visibility Toggle** — Password input field with a lock icon and an eye toggle icon.
> * **⑤ Forgot Password Link** — Right-aligned text link directing to password recovery.
> * **⑥ Log In Button** — Solid green primary submission button.
> * **⑦ Create Account Navigation Link** — Footer prompt linking to the registration screen.

#### UI Elements & Description

**1. PlanToxiFind Brand Logo**
* A branded graphic element representing the PlanToxiFind identity and application ecosystem.

**2. Welcome Header & Subtitle**
* Static text greeting returning users and instructing them to provide their registered credentials.

**3. Email Address Field**
* An input field where the user enters the email address registered with their PlanToxiFind account.

**4. Password Field & Visibility Toggle**
* An input field for the account password with a clickable eye icon to toggle masked characters on or off for verification.

**5. Forgot Password Link**
* A clickable text link that navigates the user to the Password Recovery wizard if they have forgotten their credentials.

**6. Log In Button**
* A primary filled button that validates credentials against the authentication server and logs the user into their account.

**7. Create Account Navigation Link**
* A text link at the base of the screen that directs unregistered users to the Sign Up screen.

---

### 2.3 Account Suspension Notice (Banned User Modal)

> **UI Callout Map:**
> * **① Suspension Warning Banner** — Red header banner with block/warning icon.
> * **② Violation Reason Field** — Summary of the policy violation recorded by administrators.
> * **③ Time Remaining Counter** — Countdown display indicating how many days remain before suspension lifts.
> * **④ Expiry Date Display** — Calendar date when account access will automatically be restored.
> * **⑤ Contact Support Note & Close Button** — Instructions to appeal and dialog dismiss button.

#### UI Elements & Description

**1. Suspension Warning Banner**
* An alert header that alerts the user that administrative actions have restricted their account privileges.

**2. Violation Reason Field**
* A text container displaying the formal infraction details documented by system administrators (e.g., community policy breach or spam).

**3. Time Remaining Counter**
* A dynamic metric showing the remaining suspension time in days or hours.

**4. Expiry Date Display**
* A timestamp specifying the exact date when the restriction will expire.

**5. Contact Support Note & Close Button**
* Support guidelines informing the user how to request a review, with a button to dismiss the dialog.

---

### 2.4 Sign Up Screen

> **UI Callout Map:**
> * **① Header Icon & Title** — Graphic icon and "Join PlanToxiFind" headline.
> * **② Full Name Field** — Text field with user avatar prefix icon.
> * **③ Email Address Field** — Text field for user email.
> * **④ Password Field & Security Indicator** — Password input field with reveal toggle.
> * **⑤ Terms & Privacy Agreement Checkbox** — Interactive circular checkbox with clickable legal links.
> * **⑥ Sign Up Button** — Solid green button to submit registration.
> * **⑦ Existing Account Link** — Directs users already holding accounts to the Login screen.

#### UI Elements & Description

**1. Header Icon & Title**
* Branded visual header establishing the onboarding process.

**2. Full Name Field**
* An input field where the user enters their real or preferred public display name.

**3. Email Address Field**
* An input field where the user specifies a valid email address for account confirmation and security notices.

**4. Password Field & Security Indicator**
* An input field requiring a secure password (minimum 8 characters, containing uppercase, numbers, and symbols).

**5. Terms & Privacy Agreement Checkbox**
* A mandatory circular selection toggle requiring users to read and accept the PlanToxiFind Terms of Service and Privacy Policy before proceeding.

**6. Sign Up Button**
* A primary action button that registers the user's account details and dispatches a 6-digit confirmation code to their email.

**7. Existing Account Link**
* A navigation text link allowing already registered members to return directly to the Login page.

---

### 2.5 Email Verification Screen (OTP Code)

> **UI Callout Map:**
> * **① Email Sent Illustration** — Icon illustrating code dispatch.
> * **② Target Email Notice** — Text indicating the email address to which the 6-digit code was sent.
> * **③ 6-Digit Code Input Cells** — Input field configured for entering the one-time passcode.
> * **④ Verify Code Button** — Button to validate the entered code against the authentication service.
> * **⑤ Resend Code Action** — Timed button that allows users to request a fresh OTP if the prior code expired.

#### UI Elements & Description

**1. Email Sent Illustration**
* Visual indicator showing that a verification payload has been transmitted.

**2. Target Email Notice**
* Text confirming the destination address so the user can verify they typed their email correctly.

**3. 6-Digit Code Input Cells**
* Segmented input boxes where the user types the numeric authentication code received in their inbox.

**4. Verify Code Button**
* A submission button that finalizes account activation upon successful code match.

**5. Resend Code Action**
* A button with an automated cooldown timer that generates and transmits a replacement verification code upon request.

---

### 2.6 Password Recovery Flow (Forgot & Reset Password)

```
+-----------------------------------+        +-----------------------------------+
|  Step 1: Enter Registered Email   | -----> |   Step 2: Enter Code & New Pass   |
|  (Forgot Password Screen)         |        |   (Reset Password Screen)         |
+-----------------------------------+        +-----------------------------------+
```

> **Forgot Password Callout Map:**
> * **① Screen Title & Back Arrow** — Navigation header.
> * **② Email Input Field** — Field for typing registered account email.
> * **③ Send Verification Code Button** — Submits request to dispatch reset OTP.
>
> **Reset Password Callout Map:**
> * **④ 6-Digit Code Field** — Field for the code received via email.
> * **⑤ New Password Field** — Input field for the replacement password.
> * **⑥ Confirm Password Field** — Verification field to ensure both entries match.
> * **⑦ Reset Password Action Button** — Submits update and redirects to Login.

#### UI Elements & Description

**1. Screen Title & Back Arrow**
* Navigation bar allowing users to abort the recovery operation and return to Login.

**2. Email Input Field**
* An input field to locate the account associated with the recovery request.

**3. Send Verification Code Button**
* A button that initiates the password reset token generation and sends it to the user's email.

**4. 6-Digit Code Field**
* A security field where the user inputs the authorization token proving ownership of the email.

**5. New Password Field**
* An input field where the user defines their new secure password.

**6. Confirm Password Field**
* A validation field ensuring exact typographical match with the new password.

**7. Reset Password Action Button**
* A button that updates the user credentials in the database and unlocks immediate access to log in with the new credentials.
