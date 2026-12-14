#!/bin/bash
set -euo pipefail
app=${1:?Pass the unsigned Yabai.app path}
out=${2:?Pass an output .ipa path}
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = com.example.unifiedreader
test -x "$app/Yabai"
if [[ -e "$app/embedded.mobileprovision" ]] || codesign -d "$app" 2>/dev/null; then
  echo "Refusing to publish a signed or provisioned app." >&2
  exit 1
fi
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Payload/Yabai.app"
ditto -c -k --norsrc --keepParent "$stage/Payload" "$stage/unsigned.ipa"
unzip -tq "$stage/unsigned.ipa"
mv "$stage/unsigned.ipa" "$out"
