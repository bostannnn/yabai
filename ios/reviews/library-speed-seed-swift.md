# Slice 68, first half — library speed baseline

## 1. Files

- `YabaiKit/Sources/YabaiApp/SyntheticLibrarySeeder.swift` generates the two catalogs and progress. `YabaiRoot.swift` reads the launch arguments and `YabaiAppConfiguration.swift` carries the optional count. `AppModule.swift` exposes the graph's existing catalog DAO internally. `YabaiAppGraph.swift` shares preparation across concurrent starts and waits for it before starting observers and the owner.
- `YabaiKit/Sources/CoreDatabase/RemoteCatalogTransactions.swift` adds a package-only insert-if-empty transaction. The per-source replacement API deletes existing rows and commits each source separately. The new operation checks all persisted readable items and imported archives under the writer lock, then uses the existing record mappers, batch insert and grid projection code. It never uses the unhydrated repository snapshot to decide emptiness.
- `YabaiKit/Tests/YabaiAppTests/SyntheticLibrarySeederTests.swift` covers the real graph. `YabaiUITests/W9SimulatorMeasureTests.swift` contains four simulator-only tests. This report is `reviews/library-speed-seed-swift.md`.
- No edits to the project, signing, W1–W8, Android, the plan, the design system, FeatureLibrary, YabaiUI or AppCore.

## 2. Kotlin coverage

This is iOS measurement infrastructure. No Android module or Kotlin file was assigned. No scrolling, marquee, tab-selection or performance fix is included.

## 3. Tests

Zero Kotlin tests apply, zero ported or skipped. Five Swift Testing cases cover the parser, hydration of 2,000 items with no stored sessions, refusal on relaunch with a different count, refusal before observation with one existing Grimmory item and refusal with a local import alone. The graph uses the existing Sandbox with isolated defaults, temporary storage, in-memory Keychain and HTTP requests flagged as failures.

Four XCUITests cover eight seconds on Library, eight seconds on Journal after showing the shelf, ten fast swipes up and ten down per iteration, and five swipes followed by Library reselection. The first three use three measured iterations. XCTest also runs a warm-up. LoggingMetric copies and forwards the actual XCTest metrics and prints each returned identifier, value and unit with a MEASURE prefix. Use the result bundle for XCTest's retained samples. XCTCPUMetric measures the app process, not the walkthrough's main-thread-only profiler interval. The reselect result is observational. Check `scrolledAway=true` before interpreting `firstTilesHittable`.

## 4. Data, differences and questions

Use a fresh simulator with default Library preferences. The flag is compiled into Release and ignored when absent or malformed. The parser accepts 1 through 100,000 to bound the in-memory batch. For odd counts Kavita gets the extra book. Existing content causes a single refusal log and leaves first launch, route and data alone. No reset path is provided.

At 20,000 items the two libraries are:

| Source | Library | EPUBs | In progress including reading card | Finished | Unread |
| --- | --- | ---: | ---: | ---: | ---: |
| Kavita | Harbour Press | 10,000 | 24 | 997 | 8,979 |
| Grimmory | Night Train Books | 10,000 | 24 | 997 | 8,979 |

Kavita has 2,500 four-volume book series with Kavita series IDs and book series metadata. EPUBs keep the heading **All books** and one grid tile per book. The app groups comic issues into stacks only for comics. Titles, authors, genres, tags, publication years, timestamps and clean progress are deterministic. There are no cover URLs or document files.

- Kavita's most recently added and most recently read book is **The Lighthouse at the Far End of the Northern Passage**. It occupies the reading card.
- The first In progress tile is **A Natural History of the Islands Beyond the Northern Passage, Including the Journals of the Last Lighthouse Keeper and the Charts of the Winter Expedition to the Unmapped Shores of the Polar Sea**. The second is **Letters from the Forgotten Observatory on the Ice**.
- Grimmory starts with **The Last Night Train Across the Mountains of the Moon** and **The Stationmaster’s Guide to the Lost Cities of the East**.
- The existing shelf tabs in `FeatureLibraryShelves/LibraryShelvesSections.swift` are In progress, Up next and Finished. There is no Recently added shelf. The newest titles lead the Date added sort. Up next requires comic activity. No feature behavior was changed to add either shelf.
- No fake session or credentials. The selected cached catalog can render without a session. The source picker filters out servers with no stored session, so it cannot be used to switch between the two offline catalogs. W9 stays on Kavita. The graph test switches via the owner's source action.

### Simulator assumptions

- Use an iPhone in portrait with default text size, English labels and Reduce Motion off. The app bundle is `com.example.unifiedreader`. The selected tab exposes `isSelected` on the Library and Journal tab buttons. The minimised tab bar retains the selected Library button after scrolling.
- The reading card has a Continue button. The first shelf cover has the full title as its button label, starting with “A Natural History of the Islands Beyond”. There is no shelf-specific ID. The query excludes grid identifiers. Hittability checks visibility. The current marquee runs once per mounted title, so check the trace if CPU drops in later iterations.
- All books is below the shelves in the same vertical scroll view. There is no All books navigation button. The outer scroll view is the first scroll view, as in W6. The default Last read order puts `library-grid-card-kavita:item:synthetic-1` and `library-grid-card-kavita:item:synthetic-2` first. The reselect probe uses these IDs even though the same titles also occur above the grid. A return to the reading card on a short screen can leave grid tiles below the fold.
- Simulator-only APIs used through XCTest include XCUIApplication launch arguments, XCUIElement queries, waits, selected and hittable states, taps and velocity swipes, XCTMeasureOptions, startMeasuring, XCTCPUMetric, XCTOSSignpostMetric.scrollingAndDecelerationMetric and the XCTMetric reporting callbacks. No iOS-only production API was added.

## 5. Commands and verification

### Release simulator run

From `ios/`, boot one clean iPhone simulator in Xcode. Use the same device, OS and build configuration before and after the fix. These are expected commands for the simulator reviewer.

```bash
set -o pipefail
UDID=$(xcrun simctl list devices booted -j | python3 -c 'import json,sys; [phone] = [d for group in json.load(sys.stdin)["devices"].values() for d in group if d["name"].startswith("iPhone")]; print(phone["udid"])')
xcodebuild -project Yabai.xcodeproj -scheme YabaiUITests -configuration Release \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath YabaiKit/.build/W9Derived \
  -disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile \
  -clonedSourcePackagesDirPath "$PWD/YabaiKit/.build" build-for-testing
```

For a standalone seed and visual check, install the built app and launch it with the flag. W9 also passes the flag itself, so this step is optional.

```bash
xcrun simctl install "$UDID" YabaiKit/.build/W9Derived/Build/Products/Release-iphonesimulator/Yabai.app
xcrun simctl launch --terminate-running-process "$UDID" com.example.unifiedreader -YabaiSeedSyntheticLibrary 20000
```

Run only W9. Give each run a fresh result path. Repeat the build-for-testing step after any code changes.

```bash
RUN="YabaiKit/.build/W9-$(date +%Y%m%d-%H%M%S)"
xcodebuild -project Yabai.xcodeproj -scheme YabaiUITests -configuration Release \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath YabaiKit/.build/W9Derived \
  -disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile \
  -clonedSourcePackagesDirPath "$PWD/YabaiKit/.build" -parallel-testing-enabled NO \
  -only-testing:YabaiUITests/W9SimulatorMeasureTests -resultBundlePath "$RUN.xcresult" \
  test-without-building | tee "$RUN.log"
grep 'MEASURE ' "$RUN.log"
```

### Mac checks performed

- W9's body, with just the simulator guard removed in a temporary copy, passed `swiftc -typecheck -warnings-as-errors -swift-version 6` against the macOS XCTest framework and Swift overlay. No diagnostics. This checks Swift and XCTest signatures only. No simulator build, XCUITest, CPU result, scrolling result or reselect observation was possible here.
- A temporary test ran the seeder on a graph with a fresh database and counted the projected roots. `scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests.seedThroughputProbe` ended with `SEED 20000 9.144539959000001 seconds` and `✔ Test run with 1 test in 0 suites passed after 9.229 seconds.` This was Debug. The probe was removed before the final test run.
- Adding `-c release` failed at `GenerateDSYMFile` with `Operation not permitted`. Approval for running outside the sandbox failed. Adding `-debug-info-format none` built the optimized app library, then Swift crashed optimizing the unrelated AppIntegrationTests target. Both Release test builds ended in `error: fatalError`.
- I linked a temporary `swiftc -O` executable with the resulting `libYabaiApp.a` and ran the same seeder against five fresh Mac graph databases, with isolated defaults and empty session storage. The timer covered `seed.run`, including both catalogs, projections, progress and initial selection. It excluded graph construction, the count query, hydration and rendering. Five runs gave a median of **5.96 s**. A consistently shorter seed time remains unverified. These are Mac timings, not simulator measurements.

```text
Release seed 9.330860249999999 seconds grid roots 20000
Release seed 5.964957791000001 seconds grid roots 20000
Release seed 8.7263625 seconds grid roots 20000
Release seed 5.552079166 seconds grid roots 20000
Release seed 5.187027375 seconds grid roots 20000
```

Final command from `ios/` was `scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests`. Both final runs passed. No changed file emitted warnings. SwiftPM reported an existing ZIPFoundation manifest warning about watchOS v4 on both runs. The initial clean build also showed existing unnecessary try/await warnings in DataGrimmoryTests. The full suite was never run. `git diff --check` exited successfully with no output.

```text
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.331 seconds.
✔ Suite AppListsHostsTests passed after 14.555 seconds.
✔ Test seedsBothOfflineCatalogsBeforeHydration() passed after 15.215 seconds.
✔ Suite SyntheticLibrarySeederTests passed after 15.216 seconds.
✔ Test run with 86 tests in 14 suites passed after 15.217 seconds.
```

## 6. Proposed IOS_PORT_PLAN.md update

Keep line 68 open. The first half adds guarded offline seeding and W9 for the Library and Journal idle CPU, scroll signposts plus CPU, and a non-asserting tab reselect check. The Mac graph checks pass. Record the Release simulator baseline before changing behavior. Then check Android reselect behavior, make the fixes and repeat W9 on the same simulator. No design-system change is needed for this harness.
