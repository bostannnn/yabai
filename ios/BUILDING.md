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

The [iOS workflow](../.github/workflows/ios.yml) runs on relevant pushes, pull requests to main,
and manual runs. The jobs run Swift and installer tests, check first launch and tab switching on
a disposable simulator, and build an unsigned Release IPA. The first launch gets a second try, because
a new simulator can still be busy with itself. No Apple credentials are needed.
The phone app uses fonts from `feature/reader-epub/src/main/assets/fonts/`, so keep the full
repository checkout. For local checks run the following from the repository root.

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

On a version tag the [Android release workflow](../.github/workflows/release-apk.yml)
publishes the APK first. It then runs the iOS checks and attaches `yabai-ios-unsigned.ipa`
to that release if they pass. The unsigned IPA is a build artifact. It cannot be installed
directly on an iPhone. The local installer builds from source and signs on your Mac.
