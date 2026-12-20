#!/bin/bash
# Capture the native Graphite panels using the Swift package objects from
# a recent Debug simulator build. Nothing is installed in Yabai's container.
# LOOP_DERIVED_DATA=/path/to/DerivedData ios/scripts/loop-controls.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
prod="${LOOP_DERIVED_DATA:?Provide the simulator DerivedData directory}/Build/Products/Debug-iphonesimulator"
for resource in YabaiUI.o CoreModel.o YabaiKit_YabaiUI.bundle; do
  [[ -e "$prod/$resource" ]] || { echo "Build Yabai for the Simulator first. Missing $prod/$resource" >&2; exit 1; }
done
out=$(mktemp -d "${TMPDIR:-/tmp}/yabai-loop-controls.XXXXXX")
echo "Control panels in $out"
app="$out/LoopSpecimens.app"
mkdir "$app"
cp -R "$prod/YabaiKit_YabaiUI.bundle" "$app/"
cp docs/design/loop-system/screens/base/covers/{1,3,5,6,9,31}.jpg "$app/"
python3 - "$app/Info.plist" <<'PY'
import plistlib
import sys
with open(sys.argv[1], "wb") as file:
    plistlib.dump(dict(
        CFBundleExecutable="LoopSpecimens", CFBundleIdentifier="com.example.yabai.LoopSpecimens",
        CFBundleName="LoopSpecimens", CFBundleVersion="1", CFBundlePackageType="APPL",
        CFBundleShortVersionString="1.0", MinimumOSVersion="26.0", UILaunchScreen={},
        UIApplicationSceneManifest=dict(UIApplicationSupportsMultipleScenes=False),
        UIDeviceFamily=[1, 2], UISupportedInterfaceOrientations=["UIInterfaceOrientationPortrait"],
        CFBundleSupportedPlatforms=["iPhoneSimulator"],
    ), file)
PY
xcrun --sdk iphonesimulator swiftc -parse-as-library -target "$(uname -m)-apple-ios26.0-simulator" \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -DLOOP_CONTROL_SPECIMENS \
  -I "$prod" -F "$prod" -Xlinker -dead_strip -package-name yabaikit -o "$app/LoopSpecimens" \
  ios/YabaiKit/Tests/YabaiUITests/LoopControlSpecimens.swift "$prod/YabaiUI.o" "$prod/CoreModel.o"

sim=$(xcrun simctl create "Loop QA Controls $$" com.apple.CoreSimulator.SimDeviceType.iPhone-17)
cleanup() {
  xcrun simctl shutdown "$sim" >/dev/null 2>&1 || true
  xcrun simctl delete "$sim"
}
trap cleanup EXIT
xcrun simctl boot "$sim"
xcrun simctl bootstatus "$sim" -b > "$out/boot.log"
xcrun simctl ui "$sim" appearance dark
xcrun simctl install "$sim" "$app"
for panel in library actions choices choicesChanged inputs inputsFilled notice marks inputsFocus; do
  xcrun simctl launch --terminate-running-process "$sim" com.example.yabai.LoopSpecimens "$panel"
  sleep 4
  xcrun simctl io "$sim" screenshot "$out/$panel.png"
done
echo "Control panels in $out"
