# yabai (Android and iOS reader)

Kotlin + Jetpack Compose reader for EPUB/PDF/CBZ/CBR from Kavita, Grimmory, or local files.
Package `com.example.unifiedreader`. Hilt DI, Room DB, Ktor networking, Readium (EPUB),
`PdfRenderer` (PDF). 31 Gradle modules; ownership map in `ARCHITECTURE_RULES.md`.
Screens are built from the component kit in `core:ui-components` (`AppPanel`, `AppDialog`,
`AppButton`, `AppIcons`, ...), never from raw Material `Card`/`Surface`/`Button` or the Material
Icons artifacts; a unit test enforces this. UI font: bundled Manrope at Loop's weights; icons: Loop's line glyphs (`AppIcons`).

## Read before changing code

Before writing a composable, formatter, mapper, gesture or test fake, read [docs/REUSE.md](docs/REUSE.md) and find a live caller.
Use the owner's implementation. If it lacks a capability, extend it there with a test. Features supply content, state and
callbacks. Never copy shared behaviour into a private helper. Report any exception and the behaviour that requires it.

- `ARCHITECTURE_RULES.md` is binding: keep `app` thin, no side effects in Hilt providers,
  source-specific logic in per-source classes, don't grow the listed hotspot files, and
  performance changes need measured proof. It also holds the DB-paging pattern and the
  library presentation-coherence rules.
- **`docs/design/README.md` is the first page for any design work**, on Android, iPhone and iPad: a sketch, a mockup or a screen.
  It says what the current look is (Loop as both apps ship it since 26 to 29 December 2026: two layers, piles, light and depth),
  where each part is written down, and which stylesheet a sketch links (`docs/design/loop.css`).
- **Do not draw or build from Loop 1.0.** The first prototype, `docs/design/loop-system/screens/Yabai.html`, is out of date for
  the frame, the Library, Lists and the Journal (a bright reading card, shelves, Search in the dock). It is still the drawing
  for the readers, book details, Settings, Filters and the sheets. The current prototype is
  `docs/design/loop-system/motion/index.html`; the rules and numbers are `docs/design/system/`; see "UI work" below.
- `ROADMAP.md` is the index of open work: one line per live plan with what is next in it. Start there.
- Live plans are in `docs/plans/`; each has a status section that says where work stopped:
  - `LOOP_NATIVE_PLAN.md`: the redesign, Android and iOS, screen by screen. Its "Finishing plan" section says what is
    left, in which order, and which differences from Loop are known. Start here for any UI work.
  - `READER_FEATURES_PLAN.md`: highlights and notes, bookmarks, search in the book, read aloud (2026-12-12).
  - `ANDROID_POLISH_PLAN.md`: the owner's tablet choices, what shipped and what to try on the device.
  - `ANDROID_REVIEW_PLAN.md`: Android fixes, performance checks and work carried over from earlier plans.
  - `IOS_REVIEW_PLAN.md`: the iPhone review, fixes and checks on the phone.
  - `CODE_PRACTICES_PLAN.md`: the 2026-11-05 code-practices review (duplication, coroutine and build hygiene,
    moving behaviour out of `app`).
  - `LIBRARY_DB_PAGING_PLAN.md`: the library paging/performance work.
- A plan that is finished moves to `docs/archive/` and leaves `ROADMAP.md`. The archive (the April-July 2026 docs,
  the old roadmap, the lists plan) is history: don't follow it.
- `IOS_PORT_PLAN.md` tracks the native iPhone app in `ios/`, its Android parity checklist and the remaining
  device checks. See "iOS port" below.

## UI work (design system)

**Loop decides the look, in its current form** (`docs/design/README.md` names the source for each screen): type, colour,
surfaces, icons, depth and motion. Before changing a screen, open its system page and its scene in the prototype that page
names, and compare the running app with it side by side, on a phone and on a landscape tablet. Good
design and UX come before a 1:1 match (the user, 25 December 2026): Loop gives the direction, and where the app can be
clearer, easier to reach or more beautiful than the mockup, do that and note it in the plan. A screen that works but looks
generic is not done; only the user marks a screen accepted.

`docs/design/system/` holds the kit and layout rules for every screen: `project/layout.md` (the frame),
`project/titles.md`, `project/tokens.json`, and a guideline plus a mock per kit component and screen. It records the
owner's dated decisions, so where a prototype disagrees with it the prototype is corrected in the same change. Where the
app disagrees with both, the app is wrong. `docs/archive/design/` holds the earlier studies and Shelf, the look before
Loop: history, never to be followed.

- A design decision changes the system first: edit `docs/design/system/` (component folders come from
  `tools/gen_components.py` and `tools/gen_screens.py`), republish the changed files to the artifact, correct the
  current prototype if it draws that screen and `docs/design/loop.css` if a shared value moved, then change the code.
- A sketch for a new screen links `docs/design/loop.css`, keeps the two layers, and is drawn for a phone and a landscape
  tablet in Graphite and Paper. Put this and the first two design bullets above in the brief of every session that draws.
- Margins and gaps come from `AppLayout`: `appGutter()` (16 dp on phones, 24 from 600 dp), content at
  `contentTopInset + AppLayout.contentTop`, `inset` 20 inside panels, sheets and rows. No literal dp for these.
- No screen-name titles: the rail or drawer names the screen; the bar names only a page you opened.
  `AppScreenTitle` is only for a title that is the content (a series, a list, a first-launch question).
- Reuse the kit: `AppSideSheet` (one width) with `AppPanelHeader`, `AppGroupLabel` on pages and
  `AppSheetLabel` in sheets, `AppSheetDivider`, `AppSettingsRow`, `AppBookRow`, `AppStatusPill`,
  `AppProgressBar`, `AppButtonSpinner`. A missing piece goes into the kit and the system, not a feature file.
- Enforced by rule tests in `core:ui-components` (run in CI): `FeatureMaterialImportRuleTest`,
  `AppLayoutRuleTest`, `DesignSystemRuleTest`. The last one ratchets literal dp in paddings and corner radii per
  file against `core/ui-components/src/test/design-baselines/`: a file may not gain any. After removing some,
  lower the baselines with `./gradlew :core:ui-components:testDebugUnitTest -PupdateDesignBaselines`; never
  raise them to make a test pass.

## iOS port (`ios/`)

The native SwiftUI app for iPhone targets parity with the Android app. Codex writes
the Swift; the Claude session writes the brief, builds, tests, reviews against the Kotlin, and keeps the docs.

- **Keep `IOS_PORT_PLAN.md` current. This is a rule, not a courtesy.** Before a session ends, it records there
  what was decided, what was discussed and why (the discussion log), what changed in the plan, the checklist
  lines that moved, and where work stopped. A decision that lives only in a chat is lost to the next agent.
- **Spend the user's Claude limit sparingly.** Adopted 2026-12-06, after one session used up a whole 5-hour
  limit on subagents. Binding for every session:
  - No Claude subagents and no multi-run comparisons unless you first state the rough cost and the user agrees.
  - The independent review is a second Codex session, not Claude agents. Since 26 December 2026 it runs once before a
    version, over everything since the last one, not after every slice. Claude reads each coder's report, runs the
    unit tests and spot-checks the code.
  - Parity of logic is checked with fixtures generated from the Kotlin, not by reading both sides.
  - One slice per session, started fresh from `IOS_PORT_PLAN.md`. Do not carry a long chat forward.
    Slices are started by a dispatcher session in two lanes, not by hand (`IOS_PORT_PLAN.md`, "The chain").
  - Do not hunt for differences on exotic input; the tolerance is in `IOS_PORT_PLAN.md` (Decisions).
  - Batch findings into one fix round.
  - Give Codex the next brief while the last job is being checked, and run two Codex jobs side by side when they
    write different files. Codex also writes Android screens (`LOOP_NATIVE_PLAN.md`, "How a stage runs").
- `main` includes the native port and the iPhone build 4 fixes. For new work, start from a revision that
  includes those fixes. The earlier slice workflow in `IOS_PORT_PLAN.md` used `ios-port` as its integration branch.
- `ios/AGENTS.md` holds the rules Codex reads (it does not read this file): boundaries, the module-to-target
  table, the Kotlin-to-Swift porting rules, and the report format. Change a rule there, not in a prompt.
- Codex runs from the command line with its own provider, from `ios/` so it can write nowhere else; the exact
  command and the chosen model are in `IOS_PORT_PLAN.md` ("How a slice runs"). Its default provider on this Mac
  is a work proxy: never drop the `-c model_provider=openai` override, and never edit `~/.codex/config.toml`.
- `ios/scripts/kit-test.sh` builds and tests the Swift package on the Mac (pure-logic targets need no simulator).
- A design decision still changes `docs/design/system/` first; the phone is its Compact window class.
- `feature:updates` is not ported.

## Build and test

The agent shell doesn't export `JAVA_HOME`; set it first. Since 2026-12-09 Android Studio is not installed on this
Mac: the JDK is Homebrew's `openjdk@21` and the SDK is the Homebrew command-line-tools root (platform 37.0, build
tools 36.1.0; add packages with `sdkmanager --sdk_root=$ANDROID_HOME`). A `.claude/worktrees/*` checkout has no
`local.properties`, so also set `ANDROID_HOME` there:

```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@21
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
./gradlew :app:assembleDebug
./gradlew testDebugUnitTest                      # the Android modules, ~1125 tests
./gradlew :core:common:test :core:model:test :core:network:test :data:bookorbit:test :data:grimmory:test :data:kavita:test   # the JVM modules
./gradlew :feature:library:testDebugUnitTest     # one module
```

**Which tests to run** (the user's rule for both apps, 26 December 2026: build first, test at the end). "App tests" drive the
real app on an emulator or a simulator: `src/androidTest` and `ios/YabaiUITests`. Each takes one to three minutes, and running
them again after every small fix cost whole evenings.

- While building a screen: only the unit tests of the modules you change.
- When it is done, before it is merged: all unit tests, detekt and lint, once, and one look at the running screen beside its Loop
  scene, on a phone and on a landscape tablet (iPhone: on the simulator). Fix what you see in one round. No app tests: change the
  ones your work breaks so that they compile, and name them in your report.
- Never time an animation or scrolling on an emulator or simulator. Those numbers don't count; speed is judged on the user's
  devices.
- Before a new version goes on the user's phone or tablet, once, on the final code of the app that gets it: one review by a fresh
  Codex session of everything since the last version, one round of fixes, the one to three app tests of each changed screen, and
  every walk with the pretend server (iPhone: `ios/scripts/loop-server-walks.py --release`; Android: `LoopOfflineServerTest`
  through `run_server_walk.py`). A failed one is run again alone.
- Never a whole `connectedDebugAndroidTest` or the whole `YabaiUITests`: always name the class or the test.
- One heavy job on this Mac at a time, over all sessions: a second build or test run makes both slow and fails tests on time.
  Start every `xcodebuild`, `kit-test.sh` and iPhone app-test command as `lockf -k /tmp/yabai-heavy.lock <command>`, and Gradle only
  when the PC is off: it waits for the job another session has running. Switch simulators off when they are not in use.
  One simulator at a time, too (27 December 2026): this Mac has no fan, and two at once made it so slow that tests failed on time.
  Look at `df -h` before a long run: with less than about 15 GB free, clean your own old test results first.
- **Android builds, tests and the emulator run on the owner's Linux PC,** without the lock: see "Android on the Linux PC" below.
- Put this rule in the brief of every session that builds a screen.

- `testDebugUnitTest` skips `core:common`, `core:model`, `core:network`, `data:bookorbit`, `data:grimmory` and `data:kavita`, which are
  plain Kotlin modules with a `test` task; run both lines for the full suite (CI runs both).
- CI also runs `./gradlew detekt lintDebug`. Each module's `detekt-baseline.xml` and `lint-baseline.xml` hold the
  findings from before they ran (2026-11-06): new code must pass. Regenerate a baseline (`:module:detektBaseline`,
  `:module:updateLintBaseline`) only after fixing findings, never to hide new ones. Rules: `config/detekt/detekt.yml`.
- Build settings shared by every module (SDK levels, Java 17 for all, Compose, detekt, lint) live in the convention
  plugins in `build-logic/convention` (`yabai.android.library`, `yabai.android.compose`, `yabai.jvm.library`,
  `yabai.android.application`). A module's own build file holds only its namespace and dependencies.
- Work that outlives a screen runs on the one `@ApplicationScope` scope (`AppCoroutinesModule`); a class takes a
  `CoroutineScope` parameter, never builds `CoroutineScope(SupervisorJob() + …)` itself. Tests pass `backgroundScope`
  (it doesn't run during `advanceUntilIdle`; pass the test's own scope when a test advances and expects the work).
- Inside suspend code, catch with `runSuspendCatching`, never `runCatching` (it swallows cancellation);
  `SuspendRunCatchingRuleTest` in `core:model` enforces it.

- `app` tests also compile `app/src/sharedTest` (shared with `androidTest`); the ViewModel
  test factory is `createViewModel()` in `AppViewModelTestSupport.kt`.
- A test that creates a ViewModel under `Dispatchers.setMain` must call `clearViewModel()`
  before `resetMain()`, or its collectors leak and fail an unrelated `runTest` later.
- In Robolectric tests, don't suspend inside `runBlocking` on the main thread waiting for work
  that resumes on Main (anything behind a `Dispatchers.IO` hop): the looper can't run and the
  suite hangs with no timeout. Poll while idling the looper instead (`waitForUiState { ... }`).
  If `testDebugUnitTest` stops progressing, `jstack` the Gradle Test Executor JVM.
- Room schema is v37 (`core/database/.../UnifiedReaderDatabase.kt`), no destructive fallback: every version bump
  needs a migration. `exportSchema = true` writes each version to `core/database/schemas/`: commit the new file
  with the bump (`UnifiedReaderDatabaseSchemaTest` checks every version from 36 has one) and add a
  `MigrationTestHelper` case for the new migration there. Run the tests twice after a bump: the first build
  writes the file after the test assets are merged.

## Android on the Linux PC

Since 27 December 2026. The Mac keeps the iPhone app; everything Android goes to the owner's PC (8 cores, 61 GB, RTX 5080, NixOS).
Sessions still run on the Mac and edit files here; only the work is sent there.

```bash
tools/pc-gradle.sh testDebugUnitTest :core:common:test :core:model:test :core:network:test :data:bookorbit:test :data:grimmory:test :data:kavita:test detekt lintDebug --continue
tools/pc-emulator.sh start tablet     # or phone; half a minute, then it says which one you got: emulator-5560 or emulator-5562
tools/pc-emulator.sh stop             # when you are done
tools/pc-emulator.sh reconnect        # adb lost it: the network dropped, the emulator and its data are still there
```

- **Gradle:** `tools/pc-gradle.sh <tasks>` instead of `./gradlew <tasks>`, without `lockf` (the PC has its own queue). It sends this
  checkout as it is, uncommitted changes too, and brings back test results, reports, APKs, baselines and Room schemas. All unit tests
  take about 2.5 minutes, detekt, lint and the app about 2.
- **Emulator:** Android 13, `tablet` is 2560x1600 at 320 dpi, `phone` 1080x2340 at 420, with empty data at every start. adb,
  screenshots, app tests (`am instrument`) and `run_server_walk.py --android emulator-<port>` work as with one on the Mac. Other
  sizes: `adb shell wm size` and `wm density`. Two run at the same time, one per checkout: always name yours (`adb -s emulator-<port>`),
  the other one belongs to another session. `start` ends with 73 and names the owners while both are taken. Their speed says nothing
  about the user's tablet.
- **Exit code 75: the PC is off or out of reach.** Then build on the Mac: `lockf -k /tmp/yabai-heavy.lock ./gradlew <tasks>`. Never
  retry in a loop: after a few refused logins the PC shuts this Mac out for a while.
- Not there: signed releases, the user's devices, anything for iPhone.
- Where the PC is stands in `git config yabai.pc` (never in the repo, which is public); the login is this Mac's key. The PC keeps
  everything in `~/yabai-build`. How it was set up: `tools/pc/README.md`.

## Release build (signed)

`app/build.gradle.kts` signs release builds from `ANDROID_SIGNING_*` env vars (CI uses the
same contract). Locally, the passwords live in the macOS Keychain and a helper outside the
repo supplies them without printing them:

```bash
~/.config/yabai/release-signing.sh run ./gradlew :app:assembleRelease
~/.config/yabai/release-signing.sh check         # re-verify the saved passwords
```

**On 27 December 2026 neither the keystore nor the helper was at its place on this Mac;** ask the user before a local signed build.
GitHub's release build has its own copy in its secrets.

Keystore `~/yabai.jks`, alias `key0`. The release cert SHA-256 must be
`b26aaf3bed6351e72b8bc6e6d7d4655848902e22eedc7d512bbb6680597a5baa`; check with
`apksigner verify --print-certs app/build/outputs/apk/release/app-release.apk`
(`/opt/homebrew/share/android-commandlinetools/build-tools/36.1.0/apksigner`).

## GitHub Actions

- `ci.yml` runs `testDebugUnitTest` on every push and on PRs to `main` (30 min job timeout).
- `release-apk.yml` builds a signed release APK. Pushing a version tag (`0.6.0` or `v0.6.0`)
  also publishes a GitHub Release with `yabai-<tag>.apk` attached; the tag must equal `versionName`
  in `app/build.gradle.kts` (the job fails otherwise), so bump `versionName` and `versionCode` first.
  Manual runs (`gh workflow run release-apk.yml --ref main`) only keep the APK as the run's
  `unified-reader-release-apk` artifact. Signing comes from the `ANDROID_SIGNING_*` repo secrets.
- The release notes come from `.github/scripts/release-notes.sh`: one bullet per commit since the
  previous tag, without merges, the "Release x.y.z" commit and docs-only commits. The app's updater
  shows those bullets as "What's new", so write commit subjects for people; reword the release on
  GitHub afterwards if needed (the app reads it at check time).

## In-app updater (`feature:updates`)

- Checks `bostannnn/yabai`'s latest GitHub release (once a day after the library appears, or from
  Settings › About › Version), downloads `yabai-<tag>.apk`, checks GitHub's SHA-256, the package
  name, the signing certificate and a higher `versionCode`, then installs through Android's
  `PackageInstaller`. So a release must keep the release key and raise `versionCode`.
- Debug builds never check by themselves, and their button stops at "This copy can't update
  itself" (debug key). Testing the install step needs release-signed builds on both sides.

## Device

- SDK `/opt/homebrew/share/android-commandlinetools`; adb is its `platform-tools/adb`. The emulator is on the PC
  ("Android on the Linux PC"). Debug builds are fine there; judging feel and performance still needs the user's tablet.
- The installed app is a release build. Update it with `adb install -r` of a **signed release**
  APK, which keeps its data. A debug build has a different signature and would need an
  uninstall, which wipes the library and journal: never uninstall.
- Never install a build with a lower Room version than the device has (no downgrade path).
- On the OnePlus tablet, streaming `logcat` is suppressed; use `adb logcat -d`. `screenrecord`
  is blocked by SELinux. Library timings log under the `LibraryPerf` tag
  (`LibraryPerfLog.ENABLED`, `LibraryShelvesPerfLog.ENABLED`, both on by choice).
