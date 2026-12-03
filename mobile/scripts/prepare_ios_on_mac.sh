#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$MOBILE_DIR"

echo "Checking Flutter..."
flutter --version

echo "Installing Flutter packages..."
flutter pub get

echo "Installing iOS pods..."
cd ios
pod install

cd "$MOBILE_DIR"

echo "Opening Xcode workspace..."
open ios/Runner.xcworkspace

cat <<'EOF'

Next steps in Xcode:
1. Select Runner > Runner target > Signing & Capabilities.
2. Enable Automatically manage signing.
3. Select your Apple ID Personal Team.
4. Connect your iPhone, trust the Mac, select the phone, and press Run.

If signing fails, change the bundle identifier to something unique like:
com.yourname.planttoxifind
EOF
