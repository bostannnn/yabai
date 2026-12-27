#!/bin/bash
# Builds and tests YabaiKit on the Mac. Every cache stays inside the package's .build folder, so the
# script also works inside an agent sandbox that cannot write to the home folder.
# Extra arguments go to `swift test`, for example: scripts/kit-test.sh --filter CoreModelTests
set -euo pipefail
cd "$(dirname "$0")/../YabaiKit"
cache="$PWD/.build"
export CLANG_MODULE_CACHE_PATH="$cache/module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$cache/module-cache"
# Swift asks git several questions before it builds. Apple's /usr/bin/git looks Xcode up each time where it cannot
# write its cache, as in an agent sandbox, which took up to ten seconds a question. Xcode's own git answers at once.
developer="$(xcode-select -p)"
if [ -x "$developer/usr/bin/git" ]; then export PATH="$developer/usr/bin:$PATH"; fi
exec swift test --disable-sandbox \
  --cache-path "$cache/spm-cache" \
  --config-path "$cache/spm-config" \
  --security-path "$cache/spm-security" \
  "$@"
