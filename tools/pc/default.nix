# The Linux tools the yabai Android build expects, in the usual places. Nothing is installed in the system.
{ pkgs ? import (builtins.getFlake "nixpkgs").outPath { } }:
pkgs.buildFHSEnv {
  name = "yabai-env";
  targetPkgs = p: with p; [
    jdk21 git unzip zip curl which file python3 zlib ncurses5 stdenv.cc.cc.lib expat libxml2 fontconfig freetype
    libGL libpulseaudio nss nspr dbus alsa-lib libdrm libgbm libxkbcommon vulkan-loader libbsd libuuid
    xorg.libX11 xorg.libXext xorg.libXrender xorg.libXtst xorg.libXi xorg.libXrandr xorg.libXcursor xorg.libXfixes
    xorg.libXcomposite xorg.libXdamage xorg.libxcb xorg.libSM xorg.libICE xorg.libxkbfile xorg.xcbutilcursor
  ];
  profile = ''
    export JAVA_HOME=/usr/lib/openjdk
    [ -d "$JAVA_HOME" ] || export JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
    export ANDROID_HOME=$HOME/yabai-build/sdk ANDROID_SDK_ROOT=$HOME/yabai-build/sdk
    export GRADLE_USER_HOME=$HOME/yabai-build/home
    export PATH=$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH
  '';
  runScript = "bash";
}
