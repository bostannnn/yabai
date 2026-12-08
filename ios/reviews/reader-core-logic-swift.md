# Slice 13 — FeatureReaderCore logic

Implemented the requested logic in `FeatureReaderCore`, with Swift 6 concurrency and iOS 26/macOS 26 deployment inherited from the package. No views, SwiftUI import, YabaiUI dependency, signing changes, third-party dependencies, Android changes, commits, or branches. No existing target needed modification.

## Files changed

- `YabaiKit/Package.swift`: exactly three additions: the library product, target depending on `CoreModel`, `CoreCommon`, `FeatureReaderPreferences`, and test target.
- `YabaiKit/Sources/FeatureReaderCore/`: 17 new Swift files. Sixteen correspond to Kotlin files in the inventory below; `ReaderGeometry.swift` supplies the requested Float geometry and CoreGraphics conversions. Curl files are under `Curl/`.
- `YabaiKit/Tests/FeatureReaderCoreTests/`: 14 new files: nine counterparts of in-scope Kotlin test files; four added suites (`ReaderSessionCodecTest`, `ReaderSessionStoreTest`, `ReaderActiveSessionTrackerTest`, `ImmersiveReaderOverlayTest`); `TestSupport.swift` contains the manual clock and test helpers.
- This report, `reviews/reader-core-logic-swift.md`.

## Kotlin file and declaration inventory

Read all 28 main Kotlin files and all 11 Kotlin test files, including the deferred files, before implementing the target. “All” includes the declaration's fields, cases, methods, constants and private helpers. Names below are Kotlin names; Swift retains the file names. No `feature:updates` code is involved.

### Complete logic files

| Kotlin file | Declarations covered |
|---|---|
| `ReaderActiveSessionTracker.kt` | `ReaderActiveSessionTracker` (constructor, `start`, `flushAndReset`, all fields), `ReaderLeave`. `CoroutineScope` becomes caller-owned `TaskScope`; tracker is main-actor isolated. Journal contracts already exist in `CoreModel`. |
| `ReaderOpenMode.kt` | `ReaderOpenMode`, both cases; raw strings preserve Kotlin names. |
| `ReaderSessionCodec.kt` | `enumValueOrNull`, `enumValueOrDefault`, `toReaderPreferencesMap`, `toReaderPreferencesJson`. Ordered, UTF-16 literal keys; string, number, boolean, null, object and array values; escaped slash; entire result discarded on parsing errors. |
| `ReaderSessionStore.kt` | `ReaderProgressSnapshot`, `ReaderSessionSnapshot`, `ReaderChapterPosition`, the three chapter keys, `readerSessionChapterPreferences`, `chapterPosition`, `ReaderLocator`; every `ReaderSessionStore` property/method, including both `updateSession` forms and the three intentional no-op defaults. `StateFlow` becomes `CurrentValueFlow`; maps use `ModelStringMap`. |
| `ReaderTapSide.kt` | `ReaderTapSide`, both `readerTapSide` overloads, `readerTapZoneWidth`, max-width and fraction constants. Density overload becomes points, capped at 160. |
| `ReaderWorkCoordinator.kt` | All coordinator APIs and private transitions, `ReaderWorkLease`, ended-visit and wait state, both grace constants. `EndedReaderVisit` is nested `EndedVisit`; `BackgroundWorkWait` is a signal/deadline pair with a cancellable task-group race. Retry delay remains an ignored constructor argument. |
| `ReaderZoomViewportState.kt` | `ReaderZoomLayout`, `Empty`, readiness/max-offset calculations; every state property and method, including gesture, focal zoom, pan eligibility/consumption, layout restore, reset, all animated zoom entry points and fling. All private geometry helpers and epsilon/duration constants are retained, sometimes inlined. `ReaderFrameClock`, its monotonic default and the supplied density-one spline computation are in the same file. |
| `curl/PageCurlMath.kt` | `DefaultPageCurlMaxRadiusFraction`, `PageCurlTarget`, `PageCurlAxis`, `PageCurlSheet`, all sheet methods, `resolvePageCurlTarget`, `clampPageCurlEdge`, `calculatePageCurlAxis`, `solvePageCurlRollArc`, disk projection and iteration/distance constants. |
| `curl/PageCurlTurn.kt` | `PageCurlFollow`, `PageCurlTurn` and all methods/properties, `buildPageCurlTurn`, `shouldCommitPageCurl`, both public tap constants, catch-up/corner/fold helpers and private constants. |
| `curl/PageTurnStyle.kt` | Both `PageTurnStyle` cases and `label`; saved names unchanged. |

### Mixed logic/UI files

| Kotlin file | Included | Deferred to line 49 |
|---|---|---|
| `ReaderDocument.kt` | All `ReaderDocumentState` cases and `cacheKey`, `readerFileMissingFailure`, `readerOpenFailureOf`, `openingStep`; producer body as `readerDocument(item:documentUri:documentUriProvider:) async throws`. | The `rememberReaderDocument` Compose wrapper, attempt/key-driven effects and loading-state presentation. |
| `ReaderOpening.kt` | `ReaderOpeningStep`, every `ReaderOpenFailure` and `ReaderOpenStatus` case; `ReaderOpeningState.status`/`retry`; `readerOpeningWords`, `title`, `reason`, `ReaderErrorAction`, `readerErrorActions`, `ReaderDownloadAgain`. | `ReaderOpeningState.colors`, `LocalReaderOpening`, `ReportReaderOpening`. |
| `ReaderPageNumbers.kt` | `ReaderPageNumber`, `ReaderPageNumberStyle` (`OnPaper`, `OnImage`), `readerPageNumberLeft`. Plain `ReaderColor` holds the color's Float RGBA channels. | `ReaderPageNumbers`, `ReaderPageNumberLabel`, `ReaderPageNumberPills`, `ReaderPageNumberChoiceRow`, `ReaderPageNumberChoices`, pill container/text constants. |
| `ReaderDockProgress.kt` | `orientReaderProgress`, `ReaderProgressFillRange`, `resolveReaderProgressFillRange`, `resolveReaderProgressSelection`. | `RowScope.ReaderDockProgress`, all `ReaderDockDefaults` dimensions. |
| `ReaderHost.kt` | `ReaderChrome`, `ReaderNavigationActions`, including main-actor/sendable callbacks and optional coordinator. | `ReaderScreenFactory` (all members, including `Content`), `ReaderHost`, `ReaderWorkEffect`, `ReaderWindowEffect`. |
| `ImmersiveReaderOverlay.kt` | All `ReaderOverlayState` fields and `show`/`hide`/`toggle`; `ReaderOverlayStateSaver` equivalent is `ReaderOverlaySavedState` (`Codable`, `Hashable`, `Sendable`), `savedState` and restore initializer. | `rememberReaderOverlayState`, `ImmersiveReaderOverlay`, `LocalReaderDockReach`, `ReaderToastGap`, `ReaderToastPageClearance`; auto-hide effect stays with the UI. |

### Entire files left out

| Kotlin file | Declarations left out and reason |
|---|---|
| `AndroidContextExt.kt` | `Context.findContextAncestor`: Android-only, no native counterpart. |
| `ReaderChrome.kt` | `ReaderTopBar`, `ReaderDock`, `ReaderBarButton`, `ReaderPanelSlot`, `ReaderChromeFrame`, `ReaderPanel`, `ReaderChromeDefaults` (including `stripThumbnailHeight`), `readerChromeSurface`: all line 49. |
| `ReaderOverlayTokens.kt` | `ReaderOverlayColors`, `ReaderOverlayShapes`, `ReaderOverlayTokens`, `readerOverlayTokens`: theme/UI values, line 49. |
| `ReaderPanelFooter.kt` | `ReaderPanelFooter`: composable, line 49. |
| `ReaderFactorySupport.kt` | `formatReaderFactory` and its factory implementation: composable contract, line 49. |
| `ReaderSessionLifecycle.kt` | `rememberReaderActiveSessionTracker`, `rememberReaderSessionLifecycle`, lifecycle observation/back handling: line 49. |
| `ReaderZoomGestures.kt` | `ReaderPanAxis`, `detectReaderZoomGestures`, `ReaderZoomGestureMode`, `isActive`, `Offset.isFinite`, `primaryAxis`, `primaryAxisDelta`: pointer input and handoff, line 49. |
| `ReaderOpeningLayer.kt` | `ReaderOpeningLayer`, `ReaderOpeningContent`, `ReaderOpeningLine`, `ReaderErrorContent`, `appReaderPageColors`, `ReaderOpeningWordsDelayMillis`, `ReaderOpeningLineSegment`, `ReaderOpeningLayerTag`, `ReaderErrorTag`: line 49. |
| `curl/PageCurlShader.kt` | `PageCurlAgsl`: shader/surface work, line 49. |
| `curl/PageCurlSurface.kt` | `PageCurlFrames`, `pageCurlFrames`, `PageCurlState` and all methods, `DefaultPageCurlBackTint`, `PageCurlSurface`, `isPageCurlShaderSupported`, `PageCurlShaderSurfaceApi33`, `rememberPageCurlBitmapShader`, `setRectUniform`: line 49. |
| `curl/PageCurlDragGesture.kt` | `PageCurlDrag`, `pageCurlDragGesture`, `PageCurlTapTurner` and all methods: needs surface and gesture state, line 49. |
| `curl/PageCurlDragSession.kt` | `PageCurlDragSample`, `PageCurlDragRequest`, `pageCurlDragStart`, `drivePageCurlDrag`: needs surface state, line 49. |

## Tests and parity

The module has **52 Kotlin tests**. **45 were ported and executed with the same cases, inputs, assertions and original names as Swift Testing display names**. Six are expressly deferred in the brief (one chrome-default test and five drag-session tests). One additional test among the nominal 46 checks Android API 33 shader support; its function is in the explicitly excluded `PageCurlSurface.kt`. It is preserved by name as a disabled test, with that reason, instead of importing or porting the surface. Thus there are **no weakened executed Kotlin tests; 7 deferred Kotlin tests**.

| Kotlin test file | Kotlin count | Faithfully executed | Deferred | Added Swift tests |
|---|---:|---:|---:|---:|
| `ReaderChapterPositionTest` | 4 | 4 | 0 | 2 |
| `ReaderChromeDefaultsTest` | 1 | 0 | 1 | 0 |
| `ReaderDockProgressTest` | 3 | 3 | 0 | 0 |
| `ReaderOpeningTest` | 5 | 5 | 0 | 4 |
| `ReaderPageNumbersTest` | 3 | 3 | 0 | 1 |
| `ReaderTapSideTest` | 3 | 3 | 0 | 1 |
| `ReaderWorkCoordinatorTest` | 7 | 7 | 0 | 5 |
| `ReaderZoomViewportStateTest` | 4 | 4 | 0 | 8 |
| `curl/PageCurlMathTest` | 10 | 9 | 1 | 1 |
| `curl/PageCurlTurnTest` | 7 | 7 | 0 | 1 |
| `curl/PageCurlDragSessionTest` | 5 | 0 | 5 | 0 |
| New codec/store/tracker/overlay suites | 0 | 0 | 0 | 12 |
| **Total** | **52** | **45** | **7** | **35** |

`FeatureReaderCoreTests`: **81 registered, 80 executed successfully, 1 disabled**. The 35 additions cover:

- Decimal half-up rounding for 0, 0.125, 1/3, 0.99995, negative ties and signed zero; malformed chapter metadata and Kotlin's filtering of bad start tokens.
- JSON order, literal keys, `\/`, quoted strings, integer/double/boolean/null/object/array values, duplicate keys, broken documents, and Android parser leniency. Numeric `1.0` becomes preference text `1.0`, while nested JSON serialization can render it as `1`.
- Every requested Cocoa/POSIX/URL error family; direct/provider/missing-document paths and cache keys; explicit cancellation and a cancelled provider reporting `URLError.cancelled`.
- Default arguments dispatched through a `ReaderSessionStore` existential to the concrete implementation; override dispatch for the intentional Kotlin no-op methods; snapshot equality semantics.
- Cancellation before/after waiter registration, broadcast to all waiters, deadline cancellation/cleanup, cancelled visible loads, best-effort cancellation, grace extension, idempotent leases and literal item IDs.
- Manual frames for first-frame timing, Bezier midpoint, exact zoom endpoint, stop/scope/layout/reset cancellation; independent fling axes, signed terminal distance, monotonic samples, zero velocity, the half-point edge stop and first-frame low-velocity stop.
- Tracker start/flush/reset rules, item page-count fallback, cancelled scope; overlay save/restore and interaction ticks; opening/navigation callbacks.

The manual clock advances its time and resumes due sleepers outside its mutex. Tests wait for explicit registrations/state transitions, rather than estimating animation completion using real-time sleeps. Five-second watchdogs only detect hung tests. No Kotlin fixtures were generated: this is an Android module and this slice explicitly excludes the SDK-dependent fixture route.

## Adaptations, assumptions and questions

- All geometric components and geometry calculations remain `Float`. CoreGraphics conversion is explicit. `ReaderIntRect`/`ReaderIntSize` use `Int`, as permitted by the brief. `coerceIn` with externally supplied reversed bounds throws (`ReaderZoomViewportState.init`, `PageCurlSheet.grabPoint` and the forwarding turn method); NaN page-number rounding throws. Other clamps use fixed ordered unit intervals or nonnegative max offsets, so reversed bounds cannot arise there.
- Plain `ReaderColor` is an sRGB RGBA value for `OnPaper`, avoiding a forbidden UI dependency. Line 49 must convert the page's actual UI color to/from this value. No theme constants or drawing code were introduced. Wide-gamut color-space metadata is not represented; this slice's color model assumes the existing reader palettes' sRGB values.
- `ReaderNavigationActions` is `Sendable`, with `@MainActor @Sendable` closures, but has no synthesized value equality/hash: Swift function values cannot express Kotlin function-reference equality. All plain data structs are `Hashable`/`Sendable`. State holders are main-actor observable classes as requested; tracker is also main-actor isolated.
- Kotlin's default no-op implementations for `flushPendingWrites`, `requestFlushPendingWrites`, and `replaceSession` remain protocol-extension defaults because the Kotlin bodies are genuinely empty. Defaults for nonempty required methods use distinct forwarding overloads; tests prove they reach the implementation.
- JSON parsing retains insertion order independently of Foundation dictionaries. Android JSONTokener also accepts comments, unquoted/single-quoted strings, alternate separators, hex/octal numbers, omitted array values, a leading BOM, and trailing text after the object; these are retained. The parser guards nesting at 512 levels instead of risking a Swift stack trap; malformed UTF-16 surrogate-only text is constrained by Swift String representation. No exotic-input parity claim is made. Ordinary floating JSON text is tested; every extreme Double's Java shortest-decimal spelling is not exhaustively proven. References: [Android JSONTokener](https://android.googlesource.com/platform/libcore/+/refs/heads/main/json/src/main/java/org/json/JSONTokener.java), [JSON string coercion](https://android.googlesource.com/platform/libcore/+/refs/heads/main/json/src/main/java/org/json/JSON.java), [JSONObject](https://android.googlesource.com/platform/libcore/+/refs/heads/main/json/src/main/java/org/json/JSONObject.java).
- The fling uses the supplied friction, physical coefficient, logarithmic duration/distance and 101-sample Float spline table at density 1, axes independently. Exponential/log calculations and duration use `Double`; positions use `Float`; duration is not quantized to integer milliseconds. Time is the injected frame clock's nanoseconds; duration scaling is assumed 1. The default sleeps about 1/60 s on a monotonic clock, with a display-link implementation deferred to line 49. No native momentum or platform spring is substituted. Device feel has not been tested.
- **Question, preserved Kotlin behavior:** the fling block runs on the first frame at elapsed time zero, including the `<= 0.5` consumed-pan cancellation test. The supplied spline's first sample is tiny: at 1000 points/s the fling stops on that first frame. The test pins this, instead of skipping the first callback to make the fling continue. First-frame callback timing was checked against [Compose SuspendAnimation](https://raw.githubusercontent.com/androidx/androidx/androidx-main/compose/animation/animation-core/src/commonMain/kotlin/androidx/compose/animation/core/SuspendAnimation.kt); the supplied decay formula remains the numeric specification.
- **Question, preserved Kotlin behavior:** `ReaderActiveSessionTracker.flushAndReset` reads mutable `fromPage`/`fromPercent` inside the launched body and updates them after scheduling. With queued execution, recording sees the updated positions. The Swift task retains this behavior, rather than capturing the old positions before scheduling; the test pins queued execution. Kotlin may differ with an immediate dispatcher; this port's caller-owned scope schedules asynchronous work.
- Chapter starts retain Kotlin's behavior: malformed tokens are dropped before count validation, values are not clamped to 0...1, and titles are checked for blankness without trimming their stored text.
- No iOS-only APIs were used. Foundation, Observation, Synchronization and CoreGraphics value conversions compile on macOS. No simulator or physical-device build/run was attempted.

## Commands and verification

- Read/search commands: `cat`, `sed`, `find`, `grep`, small Python inventory scripts. `rg` is unavailable in this environment, so file searches used the fallback tools within the project.
- `scripts/kit-test.sh --filter FeatureReaderCoreTests`: used during implementation; early compile errors (existing enum-case naming, a closure's optional result inference, test argument order and an unavailable test error constant) were corrected. The final focused run passed with 81 registered tests, one explicitly disabled shader test.
- `xcrun swift-format format --in-place --recursive YabaiKit/Sources/FeatureReaderCore YabaiKit/Tests/FeatureReaderCoreTests`: formatted only new files; animation files formatted again after the first-frame audit.
- `git diff --check`: clean. Forbidden-construct scan (`try!`, `fatalError`, `precondition`, `@unchecked`, `import SwiftUI`) found no matches in the new target.
- `scripts/kit-test.sh`: final full-suite result and per-target counts follow. Counts in Swift Testing's summary include disabled tests.

Final full command exited **0**, with **no compiler warnings**. Swift Testing registered **915 tests**: **910 executed successfully, 5 disabled** (the new shader gate plus four pre-existing skips).

| Target | Registered | Executed successfully | Disabled |
|---|---:|---:|---:|
| `YabaiUITests` | 125 | 125 | 0 |
| `FeatureReaderPreferencesTests` | 35 | 35 | 0 |
| `FeatureReaderCoreTests` | 81 | 80 | 1 |
| `FeatureNavigationTests` | 17 | 17 | 0 |
| `DataStumpTests` | 33 | 33 | 0 |
| `DataRepositoryTests` | 163 | 162 | 1 |
| `DataKavitaTests` | 100 | 100 | 0 |
| `DataGrimmoryTests` | 99 | 99 | 0 |
| `CoreNetworkTests` | 41 | 40 | 1 |
| `CoreModelTests` | 151 | 149 | 2 |
| `CoreDatabaseTests` | 61 | 61 | 0 |
| `CoreCommonTests` | 9 | 9 | 0 |

Exact per-target summary lines:

```text
✔ Test run with 125 tests in 19 suites passed after 0.726 seconds.
✔ Test run with 35 tests in 9 suites passed after 0.008 seconds.
✔ Test run with 81 tests in 13 suites passed after 0.003 seconds.
✔ Test run with 17 tests in 4 suites passed after 0.006 seconds.
✔ Test run with 33 tests in 5 suites passed after 0.322 seconds.
✔ Test run with 163 tests in 25 suites passed after 0.169 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.214 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.216 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.028 seconds.
✔ Test run with 151 tests in 49 suites passed after 3.134 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.378 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.019 seconds.
```

Last lines of the full command:

```text
✔ Test "a cancellation handler can launch on the scope it is being cancelled by (review P2)" passed after 0.014 seconds.
✔ Test "cancellation reaches running tasks and later launches start cancelled" passed after 0.014 seconds.
✔ Test "finished tasks are forgotten, including failed tasks" passed after 0.015 seconds.
✔ Suite TaskScopeTests passed after 0.015 seconds.
✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.016 seconds.
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.018 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.019 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.019 seconds.
```

## What IOS_PORT_PLAN.md should now say

The reviewer, not this session, should update line 13 and Status after review: `FeatureReaderCore` logic implemented; requested three dependencies; 45 Kotlin tests faithfully executed, 7 deferred (including the API-33 shader-gate test embedded in the nominal logic test set), 35 added tests; final full-suite result below. No Kotlin fixtures and no device/simulator verification. Keep line 49 responsible for all deferred declarations listed here, `ReaderOpeningState.colors`, UI color conversion, and the display-link frame clock. Carry the tracker scheduling and fling first-frame early-stop questions into the handoff. No design-system change is needed for this logic slice. The next lane-B slice remains line 49.
