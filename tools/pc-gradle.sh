#!/usr/bin/env bash
# Runs Gradle for this checkout on the owner's Linux PC, so the Mac stays free for the iPhone app.
#   tools/pc-gradle.sh testDebugUnitTest detekt lintDebug --continue
# It copies the checkout there (uncommitted changes too), builds, and brings back the test results, lint and detekt
# reports, APKs, and what a build writes into the sources (design baselines, Room schemas).
# Where the PC is comes from `git config yabai.pc` (user@address), the login from this Mac's key. Without either it ends
# with 75: build on the Mac, behind the lock.
# Runs queue on the PC itself. Do not take /tmp/yabai-heavy.lock for it.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
pc=$(git config yabai.pc) || { echo "No PC is set up; build on the Mac." >&2; exit 75; }
tree=$(basename "$PWD")
wrapper=$(mktemp -t yabai-pc)
trap 'rm -f "$wrapper"' EXIT
# IPQoS=none: this Wi-Fi can drop what ssh marks as urgent; the login then works and every command hangs.
cat > "$wrapper" <<'X'
#!/bin/sh
exec ssh -i "$HOME/.ssh/id_ed25519" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=20 -o IPQoS=none \
  -o ControlMaster=auto -o ControlPersist=30m -o ControlPath=/tmp/yabai-pc-%C "$@"
X
chmod +x "$wrapper"
"$wrapper" "$pc" true || { echo "The PC does not answer; build on the Mac." >&2; exit 75; }
rsync -a --delete -e "$wrapper" --exclude=.git --exclude=build --exclude=.gradle --exclude=.kotlin --exclude=/output \
  --exclude=/ios --exclude=local.properties --exclude=.claude ./ "$pc:yabai-build/trees/$tree/" || exit 75
started=$(date +%s)
"$wrapper" "$pc" "\$HOME/yabai-build/run.sh $(printf '%q ' "$tree" "$@")" < /dev/null
result=$?
rsync -a -e "$wrapper" --prune-empty-dirs --exclude=.gradle --exclude=.kotlin --exclude=intermediates --exclude=tmp \
  --include='*/' --include='build/test-results/**' --include='build/reports/**' --include='build/outputs/apk/**' \
  --include='src/test/design-baselines/**' --include='/core/database/schemas/**' --include='detekt-baseline.xml' \
  --include='lint-baseline.xml' --exclude='*' "$pc:yabai-build/trees/$tree/" ./ || echo "Copying the results back failed." >&2
echo "PC: ended with $result after $(( $(date +%s) - started )) s"
[ "$result" -eq 255 ] && exit 75
exit "$result"
