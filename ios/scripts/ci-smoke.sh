#!/bin/bash
# Keep personal simulators, their libraries and any other running tests intact.
# Everything given here goes to xcodebuild, for example: ci-smoke.sh -jobs 3 -resultBundlePath /tmp/Smoke.xcresult
set -euo pipefail
result=""; options=()
while [ $# -gt 0 ]; do
  if [ "$1" = -resultBundlePath ]; then result="$2"; shift 2; else options+=("$1"); shift; fi
done
cd "$(dirname "$0")/../.."
sim=$(xcrun simctl create "Yabai smoke $$" com.apple.CoreSimulator.SimDeviceType.iPhone-17)
cleanup() {
  xcrun simctl shutdown "$sim" >/dev/null 2>&1 || true
  xcrun simctl delete "$sim"
}
trap cleanup EXIT
# A new simulator sets itself up for minutes on GitHub's Mac, and an app opened meanwhile "failed to launch" there. It
# does that while the app is built.
xcrun simctl boot "$sim"
common=(-project ios/Yabai.xcodeproj -scheme YabaiUITests -configuration Release
  -destination "platform=iOS Simulator,id=$sim" -disableAutomaticPackageResolution ONLY_ACTIVE_ARCH=YES
  ${options[@]+"${options[@]}"})
xcodebuild build-for-testing "${common[@]}"
xcrun simctl bootstatus "$sim"
walk() {
  xcodebuild test-without-building "${common[@]}" -parallel-testing-enabled NO \
    -only-testing:YabaiUITests/CISmokeTests/testFirstLaunchAndTabs ${result:+-resultBundlePath "$result"}
}
# A fault of the app fails twice. A simulator that was still busy passes the second time.
if ! walk; then
  echo "::warning::The first-launch check failed once and runs again."
  if [ -e "$result" ]; then mv "$result" "${result%.xcresult}-first.xcresult"; fi
  xcrun simctl uninstall "$sim" com.example.unifiedreader || true
  xcrun simctl shutdown "$sim" || true
  xcrun simctl bootstatus "$sim" -b
  walk
fi
