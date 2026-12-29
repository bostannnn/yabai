# Building Yabai for iPhone

## Install from a Mac

Use a full Xcode installation with the iOS SDK and an Apple account signed into Xcode.
Pair your iPhone, enable Developer Mode, unlock the phone and trust the Mac. Use the same
team as the current installation to keep updating in place. Find the CoreDevice identifier with
`xcrun devicectl list devices` and the team ID in Xcode's signing details.

From the repository root, run this once with your values.

```sh
./ios/scripts/install.sh --device <CoreDevice-ID> --team <Team-ID>
```

For later updates from the current checkout, run `./ios/scripts/install.sh`. This compiles Release
with locked packages, signs with Xcode, verifies the bundle and provisioning profile, installs
in place and reads the new build number from the phone. The command never uninstalls the app.
Signing settings are passed to Xcode for this build only. A free Personal Team can require
interactive login or Keychain approval.

- `./ios/scripts/install.sh --status` shows the last verified installation and its profile expiry offline.
- `./ios/scripts/install.sh --renew` exits early until 48 hours before expiry. Within that window it
  requires the recorded app sources, paired phone, team and installed build. It requests automatic
  provisioning and installs only if the new profile expires later. If the code changed, review it and
  run a manual install. If Xcode reuses the old profile, retry later. You may need to open Xcode
  and renew after expiry. [Apple's Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account)
  apply from the profile's issue date.
- Signing and device details stay on the Mac. The local record is under
  `~/Library/Application Support/YabaiInstaller/`. Xcode outputs and `build.log` are under
  `~/Library/Caches/yabai-installer/`. A scheduler can run the renewal command on the Mac.
  The Mac must be awake and the phone reachable for an update. Cloning the repository does
  not create a schedule.

## GitHub Actions

The iPhone's checks run on the owner's Mac, not on GitHub (the owner's decision of 29 December 2026). GitHub seldom had
a free Mac, and on its macOS 26.7 five scrolling tests fail that pass here and on macOS 27, for a reason nobody found.
Before a version, run these from the repository root. The first launch makes its own simulator and removes it. The
second script finds design values that Android changed and the iPhone has not taken over yet.

```sh
python3 ios/scripts/test-install.py
python3 ios/scripts/test-gen-tokens.py
ios/scripts/kit-test.sh -j 3 --disable-automatic-resolution --no-parallel
ios/scripts/ci-smoke.sh -jobs 3
```

The Swift tests draw real windows, so two settings of the Mac matter. GitHub's has Reduce Motion on: a test that
needs an animation sets `\._accessibilityReduceMotion` to `false` itself. It also has no trackpad, so its scroll bars
would take room from the content; `kit-test.sh` turns that off there. On a Mac with only a mouse, set "Show scroll
bars" to "When scrolling" before you run them.

The [iOS workflow](../.github/workflows/ios.yml) can still be started by hand (Actions > iOS > Run workflow). It runs the
same checks and builds an unsigned IPA, which it keeps for a week. Releases carry the Android app only. The phone app
uses fonts from `feature/reader-epub/src/main/assets/fonts/`, so keep the full repository checkout. An unsigned IPA
cannot be installed directly on an iPhone. The local installer builds from source and signs on your Mac.
