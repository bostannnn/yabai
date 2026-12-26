#!/usr/bin/env bash
# An Android emulator on the owner's Linux PC that this Mac sees as its own `emulator-5560`:
#   tools/pc-emulator.sh start phone|tablet     (1080x2340 at 420 dpi, 2560x1600 at 320 dpi; empty data every time)
#   tools/pc-emulator.sh stop
# adb, screenshots, app tests and run_server_walk.py work with it as with one on the Mac. One session at a time has it:
# `start` ends with 73 while another one does. Stop it when you are done.
set -uo pipefail
adb=${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}/platform-tools/adb
pc=$(git config yabai.pc) || { echo "No PC is set up; use an emulator on the Mac." >&2; exit 75; }
socket=/tmp/yabai-pc-emulator.sock
far() { ssh -i "$HOME/.ssh/id_ed25519" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 "$@"; }
stop() {
  "$adb" -s emulator-5560 emu kill >/dev/null 2>&1
  [ -S $socket ] && { ssh -S $socket pc 'sleep 2; pkill -f "[q]emu-system.*-port 5560"' ; ssh -S $socket -O exit pc; } 2>/dev/null
  rm -f $socket "$socket.owner"
}
case "${1:-}" in
  stop) stop; echo "The PC's emulator is off.";;
  start)
    if [ -S $socket ] && ssh -S $socket -O check pc 2>/dev/null; then
      echo "Taken by $(cat $socket.owner 2>/dev/null)." >&2; exit 73
    fi
    rm -f $socket; echo "$PWD" > $socket.owner
    # 5560 and 5561 are the emulator's; 18786 is the walks' pretend server, which the emulator looks for on its own computer.
    far -fN -M -S $socket -o ServerAliveInterval=20 -o ExitOnForwardFailure=yes -L 5560:localhost:5560 -L 5561:localhost:5561 \
      -R 18786:localhost:18786 "$pc" || { rm -f $socket.owner; echo "The PC does not answer; use an emulator on the Mac." >&2; exit 75; }
    ssh -S $socket pc 'umask 077; cat > ~/.emulator_console_auth_token' < "$HOME/.emulator_console_auth_token"
    ssh -S $socket pc 'cat > ~/yabai-build/mac-adbkey.pub' < "$HOME/.android/adbkey.pub"
    ssh -S $socket pc 'rm -f ~/yabai-build/adb.log'
    ssh -S $socket pc "nohup ~/yabai-build/emulator.sh ${2:-tablet} > ~/yabai-build/emulator.log 2>&1 < /dev/null &"
    "$adb" start-server 2>/dev/null
    for _ in $(seq 1 45); do
      ssh -S $socket pc 'grep -qs "MAC LET IN" ~/yabai-build/adb.log' || { sleep 2; continue; }
      # An emulator tells the adb beside it that it is there. This one can't reach the Mac's, so that is done here.
      "$adb" devices | grep -q 'emulator-5560' || { printf '0012host:emulator:5561' | nc -w 1 localhost 5037 >/dev/null; sleep 1; }
      [ "$("$adb" -s emulator-5560 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "emulator-5560 is ready."; exit 0; }
      sleep 2
    done
    echo "It did not start:" >&2; ssh -S $socket pc 'tail -5 ~/yabai-build/emulator.log' >&2; stop; exit 1;;
  *) sed -n '2,7p' "$0"; exit 2;;
esac
