# yabai for iOS: rules for coding agents

This folder holds the native iOS port of the Android reader in the same repository. The Android app is the
specification: the port must behave the same. Read these before writing code:

- `../IOS_PORT_PLAN.md`: decisions, the order of work, the parity checklist and where work stopped.
- `../ARCHITECTURE_RULES.md`: the ownership rules apply here unchanged (thin app shell, behaviour in the module
  that owns it, source-specific logic in per-source code, no side effects in dependency wiring).
- `../docs/design/README.md`: the first page for any screen. It says what the current look is and which source to open for
  each screen. The frame, Library, Lists and Journal follow `loop-system/motion/index.html`. The first prototype,
  `loop-system/screens/Yabai.html`, is out of date for those four and still the drawing for the readers, book details,
  Settings, Filters and the sheets. `../docs/plans/LOOP_NATIVE_PLAN.md` lists what is left and the agreed exceptions.
- `../docs/design/system/`: the kit and layout rules with the owner's dated decisions. Where sources disagree, a dated
  decision there comes first, then the Android app, then the current prototype, then the first one. Say so in your report.

## Boundaries

- Write only inside `ios/`. Never change the Android code, the Gradle build, `docs/`, or any Markdown file
  outside `ios/`. If the plan or the design system needs a change, say so in your report.
- Do not commit, push, create branches, or touch signing settings.
- Do not add a third-party dependency unless the brief names it.
- Do not port `feature:updates` (the APK updater); it has no meaning on iOS.

## Layout

- `ios/YabaiKit/`: one Swift package, one target per Android module, each with its own test target.
- `ios/Yabai/`: the app target. It only assembles the kit targets, like the Android `app` module should.

| Android module | Swift target |
|---|---|
| `core:model` | `CoreModel` |
| `core:common` | `CoreCommon`: `TaskScope` (the application scope), `AppStartupTasks`, and the DataStore and SharedPreferences counterparts over UserDefaults (`PreferencesDataStore`, `StartupPreferences`); no dispatchers |
| `core:network` | `CoreNetwork` |
| `core:database` | `CoreDatabase` |
| `data:kavita`, `data:grimmory` | `DataKavita`, `DataGrimmory` |
| `data:repository` | `DataRepository`, which also takes the shared server access from `app` (sessions, the Keychain session store, address failover, token renewal, the connectivity policy) and the catalog repositories |
| `core:ui-theme` + `core:ui-components` | `YabaiUI` |
| `feature:library`, `feature:library-covers`, `feature:library-shelves` | `FeatureLibrary`, `FeatureLibraryCovers`, `FeatureLibraryShelves` |
| `feature:navigation` | `FeatureNavigation` |
| `feature:reader-core`, `-comics`, `-pdf`, `-epub`, `-preferences` | `FeatureReaderCore`, `FeatureReaderComics`, `FeatureReaderPDF`, `FeatureReaderEPUB`, `FeatureReaderPreferences` |
| `feature:downloads`, `feature:journal`, `feature:lists`, `feature:settings`, `feature:translation` | `FeatureDownloads`, `FeatureJournal`, `FeatureLists`, `FeatureSettings`, `FeatureTranslation` |
| `app`: local import, local document store, local cover cache | `DataLocal` |
| `app`: source-neutral coordination, app state, adapters that join two features | `AppCore` (logic, tested on the Mac) |
| `source:core` (the `RemoteSource` contract, capabilities, preparations; split out of `app` in 2026-12) | `AppCore` |
| `source:kavita`, `source:grimmory`: code for one server (sync services, auth helpers, page sources, coordinators; in `app` before 2026-12) | `AppKavita`, `AppGrimmory` |
| `app`: screens wiring, navigation, dependency wiring | `ios/Yabai` app target |

The Android `app` module holds about 30k lines, much of it sync and coordination logic that the architecture
rules say belongs elsewhere. On iOS none of that goes into the app target. Where each file goes is decided in
`../IOS_PORT_PLAN.md` ("The `app` split": the target order, the contract owners, the map from the survey to the
queue lines); the brief names the files. The rules that hold for every slice of it:

- A target depends only on targets below it: `CoreModel`, `CoreCommon`, `CoreNetwork`, `YabaiUI`; then
  `CoreDatabase`; the two `Data…` API clients; `DataRepository`; the feature targets; `DataLocal`; `AppCore`;
  `AppKavita`, `AppGrimmory`; the app target. The `Data…` API clients take nothing from `app`.
- `AppCore` never names a server. Where the Kotlin takes a concrete Kavita or Grimmory class, take a
  protocol (or a list of them) declared in the lowest target that owns the idea. The conforming class lives in
  its server target, and only the app target constructs it. A Hilt constructor that picks concrete sources is
  wiring: do not port it into the type.
- A feature target gets no dependency on a sibling feature that its Android module does not have (see the
  module's `build.gradle.kts`). A file from `app` that would need one goes to `AppCore`.
- If the files you were given need something from a target above yours, do not import it and do not add a
  target: stop and report the file, the line and what it needs.
- Sessions and credentials are stored in the Keychain through the one session store in `DataRepository`. Do not
  port `GrimmoryCredentialCipher` or the encrypted-preferences stores.
- A logic target that needs a plain value type or pure function from the kit (`appCount`, the toast message
  types) adds only that to `YabaiUI`, with no view.

Keep one Swift file per Kotlin file where that is practical, with the same name, so a reviewer can put them side
by side.

## Porting rules

1. Read the whole Kotlin module you are porting and all of its tests before writing Swift.
2. Same inputs give the same outputs. Do not improve, simplify or extend behaviour. If Kotlin behaviour looks
   like a bug, port it as it is and list it under "Questions" in your report.
3. Port every test of the module, with the same cases and names in Swift form. A test that cannot be ported
   (it tests a JVM or Android mechanism) is listed in the report with the reason. Add tests where a Swift
   detail could diverge from Kotlin (string case mapping, Unicode normalisation, sorting, dates, hashing).
4. Kotlin to Swift:
   - `data class` becomes a `struct` that is `Equatable`, `Hashable` and `Sendable`; `Codable` where Kotlin is
     `@Serializable`, with the same JSON field names.
   - `sealed` types become an `enum` with associated values; `object` becomes an `enum` namespace or a `static let`.
   - `suspend` becomes `async`; `Flow` becomes `AsyncSequence` in logic and `@Observable` state in UI.
   - `runSuspendCatching` becomes `do`/`catch` that rethrows `CancellationError`. Never swallow cancellation.
   - Kotlin string operations are locale-independent unless a `Locale` is passed. Match that: no
     `localizedLowercase` or locale-sensitive compare where Kotlin has none, and `Locale.ROOT` means a fixed locale.
   - `java.time` becomes Foundation dates with an explicit time zone and calendar, never the device default
     unless Kotlin uses the device default at the same place.
   - `Int` in Kotlin is 32 bit and `Long` is 64 bit: use `Int32`/`Int64` where overflow, hashing or a stored
     format depends on the width, `Int` elsewhere.
5. Swift 6 language mode with strict concurrency. No `try!`, force unwrap, `fatalError` or `@unchecked Sendable`
   outside tests.
6. Work that outlives a screen takes its task scope from the caller; a type never starts detached work by itself.

## Known traps

Every candidate port of `core:model` fell into some of these. Check your work against the list.

- **Reuse the Kotlin-compatibility helpers in `CoreModel`** (`CoreModel.swift`, `ModelStringCollections.swift`):
  UTF-16 equality and ordering, Kotlin `trim`, root-locale case mapping, `toIntOrNull`, ordered string maps and
  sets. Do not write a second copy in another target; extend these and make them `public` when needed.
- **Swift `String ==`, `hasPrefix`, `Set<String>` and `[String: …]` treat canonically equivalent text as equal**
  ("é" as one code point or as "e" plus an accent). Kotlin compares UTF-16 units. Use the UTF-16 helpers and the
  ordered, literal-keyed collections for anything Kotlin keys or compares by string.
- **`replacingOccurrences`, `range(of:)` and `contains` need `options: .literal`**, or they match across
  combining marks and change offsets.
- **Kotlin `setOf`, `mapOf`, `buildSet`, `groupBy` and `LinkedHashMap` keep insertion order.** A Swift
  `Dictionary` or `Set` does not, and the order changes on every launch. That goes for enum keys too.
- **`matches` and `matchEntire` match the whole input.** With `NSRegularExpression`, require the match range to
  cover the whole string, and remember alternation does not backtrack past a `firstMatch`.
- **Java lowercases a word-final Σ to ς.** `lowercased(with:)` with a fixed locale does; plain `lowercased()`
  does not.
- **`precomposedStringWithCompatibilityMapping` is not a full NFKC.** Follow it with a canonical composition.
- **Kotlin `trim()` and `trimEnd()` are different calls with a specific whitespace set.** Port the one that is
  written.
- **Lengths, prefixes and ranges in Kotlin are UTF-16 units**, not Swift `Character` counts.
- **Never trap.** Where Kotlin throws, the Swift function `throws`. `precondition`, `preconditionFailure` and an
  unchecked subscript count as `fatalError`.
- **Two Kotlin functions that look alike may differ on purpose** (the Kavita and Grimmory adapters do).
  Do not merge them into one helper without checking every field.
- **`by lazy` is computed once.** A computed property is not.
- **Synthesized `Codable` is not kotlinx.serialization.** A missing non-null field with a Kotlin default, a
  nullable field with a non-null default, `encodeDefaults = false`, `@SerialName` and enum or sealed wire
  formats all need a hand-written `init(from:)`, `encode(to:)` or `CodingKeys`. Use `LenientJson` from
  `CoreNetwork` for every body; URLSession has no content negotiation.
- **Ktor `timeout { requestTimeoutMillis }` is an overall deadline; `URLRequest.timeoutInterval` is an idle
  interval.** Port the first as a deadline over the whole call, body included (see `KavitaRequestDeadline` in
  `DataKavita`), and the socket timeout as `timeoutInterval`.
- **A status check before the body is read stays before it.** Where Kotlin throws on 401 from the headers
  (`throwIfKavitaError` and the like), a streamed Swift response must not read the error body first: a body that
  fails then hides the 401.
- **Stream only where Kotlin streams.** An ordinary Ktor call buffers its body before returning; only
  `prepareGet { }.execute { }` streams. Port the first with `session.data(for:)`, the second with
  `session.bytes(for:)`. Never collect `AsyncBytes` one byte at a time into `Data` for a JSON body: a 3 MB
  catalog took 0.15 s in that loop on the Mac against under 1 ms buffered (slice 5).
- **Defaulted interface methods:** defaults go on an overload that forwards to the protocol requirement, never on
  an extension method with the same signature and an empty body.
- **`coroutineScope { … awaitAll() }` throws once its parent is cancelled, even when every child returned
  normally; a Swift task group does not.** Call `try Task.checkCancellation()` after the group drains and before
  returning, and on early returns that skip the group. `awaitAll` returns results in input order; a task group in
  completion order, so reassemble by index (slice 7).
- **URLSession reports a cancelled task as `URLError(.cancelled)`, not `CancellationError`.** A Kotlin
  `catch (e: CancellationException) { throw e } catch (e: Exception) { fallback }` becomes a Swift catch that
  calls `try Task.checkCancellation()` before any fallback, retry or recorded failure; `catch is CancellationError`
  alone lets a cancelled request carry on (slice 22).
- **Never call `Task.cancel()`, `finish` or `yield` on a continuation while holding a `Mutex` that the code they
  run can take again.** Cancellation handlers and stream callbacks run synchronously, and `Mutex` is not
  recursive: a handler that launches on the same `TaskScope` deadlocked the process. Copy the handles under the
  lock and act after it (slice 12).
- **`URLComponents` is more lenient than `java.net.URI`.** It accepts and repairs raw characters (`[`, `]`, spaces)
  and invalid IPv4 octets that Java rejects, so a Kotlin parse-failure fallback never runs. Use the strict
  `RemoteURI` in `DataRepository/ServerBaseUrlValidation.swift` (internal; make it public when a target above
  needs it) where the Kotlin parses with `URI` (slice 22).
- **`Dispatchers.Main.immediate` plus a `StateFlow` collector runs its first pass before `launch` returns.** A Swift
  port that only launches a task publishes the new state later, so a second call in a row (swap, swap) reads the
  old state. Run the first pass synchronously under the type's lock, then launch the rest (slice 18).
- **`AsyncThrowingStream` calls `onTermination` while holding its own lock.** If a publisher yields under your lock and
  `onTermination` waits for that lock, a cancel during a publish deadlocks. In `onTermination` use
  `withLockIfAvailable` and drop continuations whose `yield` returns `.terminated`, or yield outside your lock
  (slice 18).
- **Pages that open one over another are one list: `NavigationStack(path:)` with `navigationDestination(for:)`.** A page
  opened by `navigationDestination(isPresented:)` that declares the next page the same way can redraw itself for up to
  two minutes with the processor busy: drawing it declares the next page, and declaring that draws it again. It comes
  and goes with the load on the Mac, and tests still pass, only slowly (the add-a-server form, 2026-12-26; the reader and
  a series, 2026-12-27). A tab's pages are `PhonePage` in `YabaiApp/PhonePages.swift`; the component rule test refuses
  `navigationDestination(isPresented:)`.
- **`onLatest(of:)` and `.task(latest:)`, not `onChange(of:)` and `.task(id:)`,** for everything the app changes by itself: a sync, a
  download, the server's answers, the state behind a page (2026-12-27). SwiftUI allows the plain ones only a few values a frame. What
  comes after that is dropped for good, and the page stays as it was: "Getting your library" stood there for good after a fast sync. The
  component rule test refuses `.task(id:)`. Plain `onChange` is for what a finger, the keyboard or the window's size changes.
- **First the value, then the notice, for state that changes in the same turn as something animated** (2026-12-28). When a change without
  an animation follows one inside `withAnimation`, SwiftUI draws the page at once, from inside the second change's `willSet`, and may not
  come back: a page that found the old value there keeps it for good. Which page it hits differs from start to start. "Show all" in the
  search closed the search and left the grid as it was in 1 to 4 starts of 14. A plain `@Observable` property stores its value after the
  notice; `AppStatePublication` and `PhoneFrame.search` store it first and then call `withMutation(keyPath:) {}`. Do the same where a page
  sometimes stays as it was.
- **A view that leaves may leave late.** When SwiftUI builds a view anew (another branch of an `if`, a modifier that comes or goes), the
  new one's `onAppear` can run before the old one's `onDisappear`, seconds before if something moves. What both share, a tracker or a
  state object, may then only be released by the one that holds it now (`LibraryListMount`).
- **No `Image(decorative:)` in the label of a context menu's row.** iOS then hides the whole row from VoiceOver. Menu icons come
  from `AppIcons.templateImage()` (2026-12-27).
- **Never write UserDefaults by reading the whole persistent domain and setting it back.** A write made by another
  call between the read and the write is lost. Write key by key under the lock every writer of that suite takes
  (`UserDefaultsStartupPreferences` does) (slice 15).

## Build and test

Pure-logic targets also build for macOS, so their tests run on the Mac without a simulator:

```bash
ios/scripts/kit-test.sh                          # everything
ios/scripts/kit-test.sh --filter CoreModelTests  # one test target
```

Use the script, not a bare `swift test`: it keeps the compiler caches inside `YabaiKit/.build`, which is what
lets it run inside an agent sandbox. Tests use Swift Testing (`import Testing`), not XCTest. The work is not
done until the script passes; paste its last lines in the report.

Inside the Codex sandbox `UserDefaults.synchronize()` returns false (the sandbox cannot write preferences), so
`CoreCommonTests` `LibraryPreferencesAdditionsTest` fails there on the startup batch's `commit` result. It passes
outside the sandbox, where the reviewing session runs the full suite: report it as a sandbox failure, not a blocker
(slice 16).

A test that needs preferences takes its suite from `PreferencesTestSupport`: `temporarySuiteName()`, then
`removeTemporarySuite(_:)` when it ends. The suite is then a file in the temporary folder. Never give a test a plain suite
name or call `removePersistentDomain`: each one leaves a file in `~/Library/Preferences`, and a burst of about 500 makes the
Mac's preferences service refuse the writes of every app until it is restarted. `TestPreferencesRuleTest` checks this.

### iPhone walks (UI tests)

The walks that need a server run together, shared out over two simulators, each with a local server of its own. The script
makes the simulators the first time ("Loop QA walks 1" and "2") and keeps them switched off for the next run:

```bash
ios/scripts/loop-server-walks.py --product X.xctestrun --only testStopping OUT   # up to three, after a change
ios/scripts/loop-server-walks.py --product X.xctestrun --release OUT             # all, before a new iPhone version
```

- Everyday work and merges need the unit tests only. A changed screen also gets the one to three walks that open it, once,
  when it is done. All of them run once before a new version goes on the user's iPhone. That is the user's rule
  (`CLAUDE.md`, "Which tests to run"), and the script refuses more than three walks without `--release`.
- Do not start them one by one: every start costs about a minute.
- Nothing else heavy runs meanwhile: start the script as `lockf -k /tmp/yabai-heavy.lock <command>`, like every build. A second build on this Mac turns seconds into minutes and fails walks on time.
- Read the "stood still for" lines even when a walk passes. XCTest waits quietly for up to a minute while an app
  keeps drawing, so a stall of 15 seconds or more is a fault in the app until shown otherwise. Find it with
  `sample <pid of the app>` during the stall; do not raise a timeout to get past it.
- A new walk calls `Walk.begin(name)` in `setUp` and gets a line in `WALKS` with the state its server starts in.

## Fixtures (logic targets)

Parity of logic is proven by data, not by reading. For a logic target, the Kotlin side writes inputs and the
outputs it produced to JSON files, and the Swift tests read the same files from
`YabaiKit/Tests/<Target>Tests/Fixtures/` and compare. Cover every public function with ordinary inputs and its
edge cases. How the Kotlin side is run is given in the brief; do not change Android code to do it unless the
brief names the file.

## Reviewing (when the brief says you are the reviewer)

You did not write the code under review. Compare the Swift target with its Kotlin module and report only what
you can show.

- Look for: a concrete input where Swift and Kotlin differ, missing functions or branches, tests that were
  dropped or weakened, and broken rules from this file. No style remarks.
- Stay on realistic data. Do not hunt for differences that need exotic input (decomposed accents, halfwidth
  forms, characters above U+FFFF, dates before 1582); mention one only if you trip over it.
- Check each claim by running a scratch test in the target's test folder, then delete it. Say for each finding
  whether you ran it or only read it.
- Write the result to `ios/reviews/<target>.md`: findings most severe first, each with the Kotlin and Swift
  file and line, the input, both results; then the count of tests ported faithfully, weakened and missing;
  then what you did not check. Change nothing else.

## UI rules (apply once screens start)

- Build screens from `YabaiUI` only; a missing piece goes into `YabaiUI` and the design system, not a feature.
- Spacing, radii, colours and type come from the generated tokens. No literal numbers for these in a feature.
- The tokens are `YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift`, written by `scripts/gen-tokens.py` from
  `../docs/design/system/project/tokens.json`. Never edit the generated file; a missing value goes into the system first.
- Icons are `AppIcon` from `YabaiUI`: Loop's line glyphs, generated by `scripts/gen-icons.py` from the Kotlin
  `AppIcons.kt` (names) and `LoopIcons.kt` (drawings) into `Generated/AppIconPaths.swift` (never edit it by hand). No SF Symbols (`Image(systemName:)`) anywhere.
- `YabaiUI` and every screen target build for iOS and macOS: iOS-only API goes behind `#if os(iOS)`. You cannot
  build for the simulator; Claude does it after you, so list every iOS-only API you relied on in the report.
- The source rules in `YabaiUITests` (`AppLayoutRuleTest`, `DesignSystemRuleTest`, `FeatureMaterialImportRuleTest`)
  scan every drawing target and `Yabai/`; a violation fails the suite. Use the kit instead of raw SwiftUI controls.
- No screen-name titles: follow `../docs/design/system/project/titles.md`.
- The phone layout is the Compact class in `../docs/design/system/project/layout.md`.

## Report

End every session with:

1. Files created or changed.
2. Kotlin files covered, and any left out with the reason.
3. Tests: how many Kotlin tests the module has, how many were ported, which were skipped and why, which were added.
4. Deviations from Kotlin behaviour, and questions.
5. Commands run and their final output lines.
6. What `../IOS_PORT_PLAN.md` should now say (you do not edit it; the reviewer does).
