#!/bin/bash
# Run the catalog, journal and list walkthroughs in one disposable simulator. A failed
# assertion leaves the bundle and the last screenshots for diagnosis.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$(mktemp -d "${TMPDIR:-/tmp}/yabai-loop-catalog.XXXXXX")
echo "Catalog walkthrough output in $out"
sim=$(xcrun simctl create "Loop QA Catalog $$" com.apple.CoreSimulator.SimDeviceType.iPhone-17)
cleanup() {
  xcrun simctl shutdown "$sim" >/dev/null 2>&1 || true
  xcrun simctl delete "$sim"
}
trap cleanup EXIT
xcrun simctl boot "$sim"
xcrun simctl bootstatus "$sim" -b > "$out/boot.log"
xcrun simctl ui "$sim" appearance dark
tests=()
while IFS= read -r method; do
  tests+=("-only-testing:YabaiUITests/LoopAcceptanceTests/$method")
done < <(sed -nE 's/^  @MainActor func (testCatalog[A-Za-z0-9_]+)\(.*/\1/p' ios/YabaiUITests/LoopCatalogWalkthroughTests.swift)
[[ ${#tests[@]} -gt 0 ]] || exit 1
tests+=("-only-testing:YabaiUITests/LoopJournalListsWalkthrough")
# Allow incremental simulator-only builds independent of the development workspace.
build=(-jobs 3 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO)
if [[ -n "${LOOP_DERIVED_DATA:-}" ]]; then
  build+=("-derivedDataPath" "$LOOP_DERIVED_DATA")
fi
status=0
xcodebuild test -project ios/Yabai.xcodeproj -scheme YabaiUITests \
  -configuration Debug -destination "platform=iOS Simulator,id=$sim" \
  -disableAutomaticPackageResolution -skipPackageUpdates -parallel-testing-enabled NO \
  "${build[@]}" \
  -resultBundlePath "$out/run.xcresult" "${tests[@]}" 2>&1 | tee "$out/run.log" || status=$?
if [[ -d "$out/run.xcresult" ]]; then
  xcrun xcresulttool export attachments --path "$out/run.xcresult" --output-path "$out/attachments"
  python3 - "$out" <<'PY'
import json
from pathlib import Path
import re
import shutil
import sys
out = Path(sys.argv[1])
folder = out / "attachments"
for group in json.loads((folder / "manifest.json").read_text()):
    for item in group["attachments"]:
        name = item["suggestedHumanReadableName"].split("_")[0]
        if re.fullmatch(r"[a-zA-Z0-9-]+", name) and not item.get("isAssociatedWithFailure"):
            frame = folder / item["exportedFileName"]
            if frame.suffix.lower() == ".png":
                shutil.copyfile(frame, out / (name + ".png"))
PY
fi
echo "Catalog walkthrough output in $out"
exit "$status"
