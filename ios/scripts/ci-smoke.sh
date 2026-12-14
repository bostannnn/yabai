#!/bin/bash
# Keep personal simulators, their libraries and any other running tests intact.
set -euo pipefail
cd "$(dirname "$0")/../.."
sim=$(xcrun simctl create "Yabai smoke $$" com.apple.CoreSimulator.SimDeviceType.iPhone-17)
cleanup() {
  xcrun simctl shutdown "$sim" >/dev/null 2>&1 || true
  xcrun simctl delete "$sim"
}
trap cleanup EXIT
xcodebuild test -project ios/Yabai.xcodeproj -scheme YabaiUITests \
  -configuration Release -destination "platform=iOS Simulator,id=$sim" \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO ONLY_ACTIVE_ARCH=YES \
  -only-testing:YabaiUITests/CISmokeTests/testFirstLaunchAndTabs "$@"
