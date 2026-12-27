#!/usr/bin/env bash
# Android emulators on the owner's Linux PC that this Mac sees as its own, two at most, `emulator-5560` and `emulator-5562`:
#   tools/pc-emulator.sh start phone|tablet     (1080x2340 at 420 dpi, 2560x1600 at 320 dpi; empty data every time)
#   tools/pc-emulator.sh stop
#   tools/pc-emulator.sh reconnect              (the network dropped; the emulator and its data are still there)
# `start` says which one this checkout got. adb, screenshots, app tests and run_server_walk.py work with it as with one on
# the Mac. A checkout has one at a time; `start` ends with 73 while both are taken. Stop yours when you are done.
set -uo pipefail
adb=${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}/platform-tools/adb
pc=$(git config yabai.pc) || { echo "No PC is set up; use an emulator on the Mac." >&2; exit 75; }
me=$(git rev-parse --show-toplevel)
# IPQoS=none: as in pc-gradle.sh.
far() { ssh -i "$HOME/.ssh/id_ed25519" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 -o IPQoS=none "$@"; }
# One connection per emulator; the file beside its socket names the checkout that has it.
use() { port=$1; name=emulator-$1; nr=${1#5560}; socket=/tmp/yabai-pc-emulator$nr.sock; }
taken() { [ -S $socket ] && ssh -S $socket -O check pc 2>/dev/null; }
mine() { for p in 5560 5562; do use $p; taken && [ "$(cat $socket.owner 2>/dev/null)" = "$me" ] && return; done; return 1; }
free() { for p in 5560 5562; do use $p; taken || return 0; done; return 1; }
stop() {
  "$adb" -s $name emu kill >/dev/null 2>&1
  [ -S $socket ] && { ssh -S $socket pc "sleep 2; pkill -f '[q]emu-system.*-port $port'" ; ssh -S $socket -O exit pc; } 2>/dev/null
  rm -f $socket "$socket.owner"
}
connect() {
  rm -f $socket
  # When the network drops, the PC keeps its end of the old connection, and with it the ports. Only this script's own one is ended.
  local old="yabai-build/tunnel$port.pid"
  far "$pc" "[ -f $old ] && ps -o cmd= -p \$(cat $old) | grep -q '^sshd' && kill \$(cat $old) && sleep 1; rm -f $old"
  # The emulator's two ports, and three for the walks' pretend server, which the emulator looks for on its own computer.
  local walk=$((18786 + (port - 5560) * 5))
  far -fN -M -S $socket -o ServerAliveInterval=20 -o ExitOnForwardFailure=yes \
    -L $port:localhost:$port -L $((port + 1)):localhost:$((port + 1)) \
    -R $walk:localhost:$walk -R $((walk + 1)):localhost:$((walk + 1)) -R $((walk + 2)):localhost:$((walk + 2)) \
    "$pc" || { echo "The PC does not answer; use an emulator on the Mac." >&2; exit 75; }
  ssh -S $socket pc "echo \$PPID > $old"
}
# An emulator tells the adb beside it that it is there. This one can't reach the Mac's, so that is done here.
announce() {
  "$adb" devices | grep -q "$name" || { printf "0012host:emulator:$((port + 1))" | nc -w 1 localhost 5037 >/dev/null; sleep 1; }
  [ "$("$adb" -s $name shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && echo "$name is ready."
}
case "${1:-}" in
  reconnect)
    for p in 5560 5562; do use $p; [ "$(cat $socket.owner 2>/dev/null)" = "$me" ] && break; port=; done
    [ -n "$port" ] || { echo "This checkout has no emulator on the PC."; exit 1; }
    taken || connect
    "$adb" start-server 2>/dev/null
    for _ in 1 2 3 4 5; do announce && exit 0; sleep 1; done
    echo "It is not there any more; stop and start it." >&2; exit 1;;
  stop) mine || { echo "This checkout has no emulator on the PC."; exit 0; }; stop; echo "$name on the PC is off.";;
  start)
    mine && { echo "This checkout already has $name; stop it first." >&2; exit 73; }
    free || { echo "Both are taken: $(cat /tmp/yabai-pc-emulator*.sock.owner 2>/dev/null | tr '\n' ' ')" >&2; exit 73; }
    connect; echo "$me" > $socket.owner
    ssh -S $socket pc "pkill -f '[q]emu-system.*-port $port' && sleep 3" # one left behind by a connection that broke
    ssh -S $socket pc 'umask 077; cat > ~/.emulator_console_auth_token' < "$HOME/.emulator_console_auth_token"
    ssh -S $socket pc 'cat > ~/yabai-build/mac-adbkey.pub' < "$HOME/.android/adbkey.pub"
    ssh -S $socket pc "rm -f ~/yabai-build/adb$nr.log"
    ssh -S $socket pc "nohup ~/yabai-build/emulator.sh ${2:-tablet} $port > ~/yabai-build/emulator$nr.log 2>&1 < /dev/null &"
    "$adb" start-server 2>/dev/null
    for _ in $(seq 1 45); do
      ssh -S $socket pc "grep -qs 'MAC LET IN' ~/yabai-build/adb$nr.log" || { sleep 2; continue; }
      announce && exit 0
      sleep 2
    done
    echo "It did not start:" >&2; ssh -S $socket pc "tail -5 ~/yabai-build/emulator$nr.log" >&2; stop; exit 1;;
  *) sed -n '2,7p' "$0"; exit 2;;
esac
