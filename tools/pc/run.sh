#!/usr/bin/env bash
# run.sh <tree> <gradle arguments>: one Gradle run on this PC, inside the Linux environment.
cd ~/yabai-build/trees/"$1" || exit 2; shift
exec flock ~/yabai-build/heavy.lock ~/yabai-build/env/result/bin/yabai-env -c "./gradlew --parallel --build-cache --max-workers=8 --console=plain $(printf "%q " "$@")"
