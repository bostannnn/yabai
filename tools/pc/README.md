# The Linux PC that builds Android

`tools/pc-gradle.sh` and `tools/pc-emulator.sh` run on the Mac and use these files on the PC, in `~/yabai-build`. Nothing is installed
in the system there; deleting that folder removes everything (besides `~/.android` and one line in `~/.ssh/authorized_keys`).

| On the PC | What |
|---|---|
| `env/default.nix`, `env/result` | The usual Linux folders and libraries for Gradle and the emulator, which NixOS doesn't have (`default.nix` here) |
| `run.sh` | One Gradle run at a time, inside that environment |
| `emulator.sh` | An emulator without a window, drawn by the graphics card. Two fit at the same time: ports 5560 and 5561, and 5562 and 5563 |
| `sdk/` | Android SDK: platforms 36 and 37.0, build tools 36.0.0 and 36.1.0, platform tools, emulator, the Android 13 Google APIs image (x86_64) |
| `home/` | Gradle's own folder, with JetBrains Java 21 in `jdks/jetbrains-21`, named in `home/gradle.properties` |
| `trees/<worktree>/` | A copy of each checkout that built there. Safe to delete |

After changing a file here, copy it over: `rsync tools/pc/run.sh tools/pc/emulator.sh <pc>:yabai-build/`.

To set up another PC with Nix:

1. Let this Mac in (`ssh-copy-id -i ~/.ssh/id_ed25519.pub user@address`) and run `git config yabai.pc user@address`.
2. Copy `default.nix` to `~/yabai-build/env/` and build it there:
   `nix-build -E 'import ./env/default.nix { pkgs = import (builtins.getFlake "nixpkgs").outPath { }; }' -o env/result`
3. Unpack Google's command-line tools into `sdk/cmdline-tools/latest`, copy the accepted `licenses` folder from the Mac's SDK, and
   install the packages above with `sdkmanager`.
4. If Gradle can't fetch JetBrains Java there, download it on the Mac, compare its checksum and unpack it as above.

What went wrong the first time: Steam downloads fill the line and make everything else look broken; JetBrains' server stalled from the
PC; and checking a login every few seconds made the PC refuse this Mac.
