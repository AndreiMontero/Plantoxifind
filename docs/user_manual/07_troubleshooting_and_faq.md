# PlanToxiFind — User Manual
## Chapter 7: Troubleshooting & Frequently Asked Questions (FAQ)

---

### 7.1 Mobile Application Troubleshooting

#### 1. Camera Access Permission Denied
* **Symptom:** Opening the Camera scanner displays a black screen or the error message *"Camera permission required"*.
* **Resolution:**
  1. Open your Android device **Settings** $\rightarrow$ **Apps** $\rightarrow$ **PlanToxiFind**.
  2. Tap **Permissions** $\rightarrow$ **Camera**.
  3. Select **"Allow only while using the app"**.
  4. Force close and relaunch PlanToxiFind.

#### 2. Identification Returns "Uncertain Result" or "May Be Harmful (Unknown)"
* **Cause:** The machine learning model requires sufficient botanical features (leaf margins, venation patterns, color contrast). Blurry, shadowed, or distant photos lower classification confidence.
* **Resolution Guidelines:**
  * **Frame a Single Leaf or Cluster:** Position the camera 10–20 cm away from a distinctive leaf or flower.
  * **Eliminate Background Clutter:** Avoid capturing human hands, multiple competing weeds, or high glare.
  * **Use the Torch / Flash:** In indoor or shaded areas, tap the Flash icon in the top right to illuminate leaf textures.
  * **Request Community Expert Review:** If still uncertain, tap *"Post for Expert Verification"* to have certified botanists inspect the specimen.

#### 3. Offline Identification Behavior
* **Functionality:** PlanToxiFind incorporates an on-device TensorFlow Lite model.
  * **Offline Capable:** Real-time camera plant classification, viewing cached catalog records, and reading first-aid protocols.
  * **Online Required:** Community feed browsing, publishing posts, submitting comments, and applying for Expert verification.
* **Resolution:** Reconnect to cellular data or Wi-Fi to sync new forum replies or account status updates.

#### 4. Verification OTP Email Not Received
* **Symptom:** No 6-digit confirmation code arrives in your inbox after registering or requesting a password reset.
* **Resolution:**
  1. Check your email **Spam / Junk** or **Promotions** folder.
  2. Ensure the email address entered does not contain typographical errors.
  3. Return to the app and wait for the 60-second cooldown timer to elapse, then tap **"Resend Code"**.

#### 5. "Account Suspended" Alert
* **Symptom:** An alert dialog appears on login stating *"Account Suspended"*.
* **Resolution:**
  * Read the **Violation Reason** and **Lifted On** date. Suspensions are enacted by administrators following violations of community posting guidelines (e.g., spam, harassment, intentionally submitting harmful plant advice).
  * Wait for the duration to elapse, or contact the PlanToxiFind administrative team if you believe the action was taken in error.

---

### 7.2 Admin Web Dashboard Troubleshooting

#### 1. "Unauthorized / Session Expired" Redirect
* **Cause:** Administrative authentication tokens are time-limited to protect data integrity.
* **Resolution:** If inactive for extended periods, navigate back to `/login` and sign in again.

#### 2. Plant Image Upload Failure
* **Cause:** Image files larger than 10 MB or unsupported image formats.
* **Resolution:** Ensure botanical reference photos are in `.jpg`, `.png`, or `.webp` format and compressed below 5 MB.

#### 3. Expert Verification Document Inconclusive
* **Guideline:** If a submitted PRC ID photograph is blurry, obscured by glare, or lacks a legible license number:
  1. Click **"Reject Verification"** on the dossier card.
  2. In the rejection prompt, type: *"PRC ID photo is illegible. Please submit a well-lit photo showing your name, license number, and expiration date."*
  3. The applicant will receive a notification and can resubmit through their mobile app.

---

### 7.3 Frequently Asked Questions (FAQ)

**Q: Can PlanToxiFind substitute for medical consultation in a poisoning emergency?**  
**A:** No. PlanToxiFind is an educational and early-warning screening tool. If a child, pet, or individual ingests a suspected toxic plant, immediately seek emergency medical care or contact the **National Poison Management and Control Center (NPMCC)** at (02) 8524-1078 or (02) 8554-8400.

**Q: Who qualifies as a "Verified Expert" on PlanToxiFind?**  
**A:** Certified botanists, licensed agriculturists, horticulturists, pharmacologists, toxicologists, and accredited biological researchers holding valid professional credentials (such as a Philippine PRC license or institutional faculty accreditation).

**Q: Is PlanToxiFind limited to toxic plants only?**  
**A:** The model is trained on both toxic species common to NCR (such as *Dieffenbachia*, *Nerium oleander*, *Ricinus communis*, *Datura*, *Zamioculcas zamiifolia*) and safe common lookalikes to prevent false panics.

**Q: Can I use PlanToxiFind without creating an account?**  
**A:** Yes. Guest users can access the AI Camera Scanner, Encyclopedia, and First Aid protocols immediately. An account is only required to post in the community forum, submit comments, and apply for Expert verification.
