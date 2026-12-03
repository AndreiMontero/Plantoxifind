# Installing PlantToxiFind on an iPhone

This guide is for installing the Flutter iOS app on your own iPhone for thesis/demo testing.

## What You Need

- A Mac with Xcode installed from the Mac App Store.
- Flutter installed on the Mac.
- CocoaPods installed on the Mac.
- Your iPhone and a USB cable.
- Your Apple ID signed in to Xcode.

The current iOS bundle identifier is:

```text
com.planttoxifind.mobile
```

If Xcode cannot sign this bundle ID with your free Apple ID, change it in Xcode to something unique, for example:

```text
com.yourname.planttoxifind
```

## Fast Setup on the Mac

From the repo root on the Mac:

```bash
bash mobile/scripts/prepare_ios_on_mac.sh
```

The script runs `flutter pub get`, runs `pod install`, and opens the Xcode workspace.

## Manual Setup on the Mac

From the repo root:

```bash
cd mobile
flutter pub get
cd ios
pod install
cd ..
open ios/Runner.xcworkspace
```

## Xcode Signing

In Xcode:

1. Select `Runner` in the left project navigator.
2. Select the `Runner` target.
3. Open `Signing & Capabilities`.
4. Turn on `Automatically manage signing`.
5. Select your Apple ID Personal Team.
6. Connect your iPhone by USB and trust the computer on the phone.
7. Select your iPhone as the run destination.
8. Press Run.

If iOS asks for Developer Mode, enable it on the iPhone, restart the phone if prompted, then run again.

## After Install

On the iPhone:

1. Open PlantToxiFind.
2. Log in.
3. Create a post.
4. Tap `Use current location`.
5. Allow location permission.
6. Confirm the detected location appears.
7. Submit the post and verify it appears in the community feed.
8. Test one post with location permission denied and confirm it still submits as `Unknown`.

## Important Limits

- Windows cannot build or install the iOS app directly.
- A free Apple ID can install to your own device for testing, but the provisioning profile can expire after 7 days.
- TestFlight or App Store distribution requires paid Apple Developer Program membership.
- For the thesis demo, reinstall from the Mac close to the demo day so the free provisioning profile is fresh.
