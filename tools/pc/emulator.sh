#!/usr/bin/env bash
# emulator.sh <phone|tablet> [port]: a headless Android 13 emulator on this PC, on that port and the next, with empty data.
# The Mac's side is tools/pc-emulator.sh.
set -u
case "${1:-}" in
  phone) w=1080 h=2340 d=420;;
  tablet) w=2560 h=1600 d=320;;
  *) echo "phone or tablet?" >&2; exit 2;;
esac
export port=${2:-5560}
name=loop_33_$port
export ANDROID_AVD_HOME=$HOME/yabai-build/avd
mkdir -p "$ANDROID_AVD_HOME/$name.avd"
printf 'path=%s\ntarget=android-33\navd.ini.encoding=UTF-8\n' "$ANDROID_AVD_HOME/$name.avd" > "$ANDROID_AVD_HOME/$name.ini"
cat > "$ANDROID_AVD_HOME/$name.avd/config.ini" <<X
AvdId=$name
abi.type=x86_64
hw.cpu.arch=x86_64
hw.cpu.ncore=4
hw.ramSize=4096
disk.dataPartition.size=6442450944
hw.gpu.enabled=yes
hw.keyboard=yes
hw.mainKeys=no
hw.lcd.width=$w
hw.lcd.height=$h
hw.lcd.density=$d
image.sysdir.1=system-images/android-33/google_apis/x86_64/
tag.id=google_apis
X
# The driver of the graphics card is where NixOS keeps it, not where the emulator looks.
export LD_LIBRARY_PATH=/run/opengl-driver/lib VK_ICD_FILENAMES=/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json DISPLAY=${DISPLAY:-:0}
# The emulator only lets in keys it knows. It gets this PC's by itself, and the Mac's public one from here.
let_mac_in() {
  local at=localhost:$((port + 1))
  # An adb of its own, which ends with this.
  export ANDROID_ADB_SERVER_PORT=$((port + 1000))
  for _ in $(seq 1 60); do
    adb connect $at >/dev/null
    if [ "$(adb -s $at shell getprop sys.boot_completed | tr -d '\r')" = 1 ]; then
      adb -s $at root; sleep 2; adb connect $at
      adb -s $at push ~/yabai-build/mac-adbkey.pub /data/local/tmp/mac.pub
      adb -s $at shell 'cat /data/local/tmp/mac.pub >> /data/misc/adb/adb_keys; chown system:shell /data/misc/adb/adb_keys; chmod 640 /data/misc/adb/adb_keys; tail -c 60 /data/misc/adb/adb_keys'
      # Android's "Viewing full screen" notice would lie over the first book a test opens.
      adb -s $at shell settings put secure immersive_mode_confirmations confirmed
      adb -s $at unroot; sleep 1; adb kill-server; echo "MAC LET IN"; return
    fi
    sleep 1
  done
}
[ -f ~/.android/adbkey ] || "$HOME/yabai-build/env/result/bin/yabai-env" -c "mkdir -p ~/.android; adb keygen ~/.android/adbkey"
export -f let_mac_in
"$HOME/yabai-build/env/result/bin/yabai-env" -c let_mac_in > ~/yabai-build/adb${port#5560}.log 2>&1 &
exec "$HOME/yabai-build/env/result/bin/yabai-env" -c "exec emulator -avd $name -port $port -no-window -no-audio -no-boot-anim \
  -no-snapshot -wipe-data -gpu ${YABAI_GPU:-host}"
