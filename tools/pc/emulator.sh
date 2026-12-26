#!/usr/bin/env bash
# emulator.sh <phone|tablet>: one headless Android 13 emulator on this PC, on ports 5560 and 5561, with empty data.
# The Mac's side is tools/pc-emulator.sh.
set -u
case "${1:-}" in
  phone) w=1080 h=2340 d=420 name=loop_33_phone;;
  tablet) w=2560 h=1600 d=320 name=loop_33_tablet;;
  *) echo "phone or tablet?" >&2; exit 2;;
esac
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
  export ANDROID_ADB_SERVER_PORT=5038
  for _ in $(seq 1 60); do
    adb connect localhost:5561 >/dev/null
    if [ "$(adb -s localhost:5561 shell getprop sys.boot_completed | tr -d '\r')" = 1 ]; then
      adb -s localhost:5561 root; sleep 2; adb connect localhost:5561
      adb -s localhost:5561 push ~/yabai-build/mac-adbkey.pub /data/local/tmp/mac.pub
      adb -s localhost:5561 shell 'cat /data/local/tmp/mac.pub >> /data/misc/adb/adb_keys; chown system:shell /data/misc/adb/adb_keys; chmod 640 /data/misc/adb/adb_keys; tail -c 60 /data/misc/adb/adb_keys'
      adb -s localhost:5561 unroot; sleep 1; adb kill-server; echo "MAC LET IN"; return
    fi
    sleep 1
  done
}
[ -f ~/.android/adbkey ] || "$HOME/yabai-build/env/result/bin/yabai-env" -c "mkdir -p ~/.android; adb keygen ~/.android/adbkey"
export -f let_mac_in
"$HOME/yabai-build/env/result/bin/yabai-env" -c let_mac_in > ~/yabai-build/adb.log 2>&1 &
exec "$HOME/yabai-build/env/result/bin/yabai-env" -c "exec emulator -avd $name -port 5560 -no-window -no-audio -no-boot-anim \
  -no-snapshot -wipe-data -gpu ${YABAI_GPU:-host}"
