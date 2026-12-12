# Slice 45 review · YabaiApp

**Keep line 45 open.** The graph has counterparts for all 130 declarations in the brief, including the empty maps and process entry point. I found no split singleton or missing server contribution. Construction already runs observers and changes preferences, and the book URL selection rule still lives in the assembly.

## Findings

### 1. P2 · Construction starts 13 tasks and can rewrite startup preferences

**Ran** `beforeStart` three times on the Mac. I seeded only `theme_mode=graphite` in the startup suite, as in `YabaiAppTests.swift:209–213`, constructed a graph and never called `start()`. I then edited `page_number_visible` in its data suite.

- **Kotlin** — `UnifiedReaderApp.kt:10–13` reads and applies Graphite at process entry. It does not construct an owner or write preferences there. Once Hilt requests the store, `AppPreferencesModule.kt:40–46` and `SettingsPreferencesStore.kt:80–90` do eagerly collect and update the startup cache. The issue is the explicit iOS requirement to leave the graph idle until start. Android also has eager stores.
- **Swift** — `YabaiAppGraph.swift:33–64`, `AppPreferencesModule.swift:30–45` and `AppModule.swift:125–126` start seven preference collectors, five comics watches and the cancellation bridge. See `FeatureSettings/SettingsPreferencesStore.swift:32–43` and `FeatureReaderComics/ComicsReaderSessionAdapter.swift:27–45`. Each run showed **13 application tasks, 0 owner tasks**. The graph retained Graphite but the startup suite changed to `system`. The page-number flow received the edit, direction and mode hydrated, and page color loaded. There was no path subscription or reader hydration. After cancellation the same flow ignored further edits.

`YabaiAppTests.swift:115–118` checks only the still-idle parts. A test of zero tasks and unchanged startup storage before start would catch this. The eager kit constructors need a deferred launch mechanism to meet this requirement while preserving the first synchronous snapshots and cancellation before start.

### 2. P2 · The assembly still decides which book file to open

**Ran** `bookChoice` and `localArchive`. **Read** the iOS EPUB call site. For an offline Grimmory PDF, I tried no file, a temporary cache file, then both a download and a cache file. I also resolved an imported local CBZ.

- **Kotlin** — `AppReaderModule.kt:67–73,85–91` chooses the local URI, then the first supporting download's stored URI, then the source read cache. The PDF results are nil, cache, download. The local item resolves to its import.
- **Swift** — `AppReaderModule.swift:19–26,38,46–54` gives the same results. The closure itself implements the fallback order. `AppStateAssembly.swift:74–77` supplies the existing access and preparation rules to the reader coordinator. Neither `AppCore/ReadableAccessResolver.swift:22–31` nor `AppCore/RemoteReaderContentPreparer.swift:34–47` selects among those URLs.

This is an ownership violation under the brief and `IOS_PORT_PLAN.md:2326`. There is no observed wrong file. The missing piece is a source-neutral URL resolver in the kit. The assembly can then pass its method to both factories. The brief specifically asked for a handoff if that rule had no Swift home.

### 3. P3 · The test inventory misses the post-refactor assembly contracts

**Ran** `contracts` and `bothServers`. **Read** the permanent assertions. The zero-test premise in the brief and `app-assembly-swift.md:159` predates the new tests documented in `SOURCE_REFACTOR_PLAN.md:490–500`.

- **Kotlin** — `RemoteSourceAssemblyTest.kt:10–49` feeds the providers Grimmory first, expects Kavita first, verifies empty results, and checks that address resets are deferred, ordered and inert for an empty map. `RemoteSourceContributionsContractTest.kt:18–102` and `RemoteSourcesContractTest.kt:12–34` also pin the concrete collaborators and map coverage.
- **Swift** — `YabaiAppTests.swift:121–154` builds the real graph in four configurations. It checks ordered source IDs, keys, shelf kinds and two concrete Kavita types. `RemoteSourceContributionsModule.swift:53–56` always inserts Kavita first. The permanent test never supplies the reversed map, invokes the address adapters or checks most concrete types. For example, swapping the two cover-access values would leave the key assertion at line 135 green. The scratch checks passed with the expected concrete types, ordered clients, reversed input and empty reset. These checks disappear with the scratch file.

## Kotlin test accounting

I counted **9 assembly-related cases** by the assertions retained in `YabaiAppTests`. **2 faithful, 6 weakened, 1 missing.** No one-to-one named ports were added. JVM annotation reflection itself has no Swift counterpart. The concrete objects and map results can be checked directly.

| Kotlin cases | Faithful | Weakened | Missing | Permanent Swift evidence |
|---|---:|---:|---:|---|
| `RemoteSourceAssemblyTest.kt:10–49` | 1 | 1 | 1 | Empty projections and lists covered. Health order lacks deliberately reversed input. Deferred address reset is absent here. Earlier `AppCoreTests/AppNetworkChangeCoordinatorTest.swift:84–109` covers the nonempty handoff and order, omitting the empty reset. |
| `RemoteSourceContributionsContractTest.kt:18–102` | 1 | 4 | 0 | All 12 empty maps exercised. Cover/connectivity, download/progress/journal, reader subsets and shelf clients have partial type checks or only keys, IDs and kinds. |
| `RemoteSourcesContractTest.kt:12–34` | 0 | 1 | 0 | Source keys and IDs covered. Concrete source types and completeness against all nonlocal enum cases are unasserted. |

Two further cases in `RemoteSourcesContractTest.kt:36–67` test source capabilities independently of the modules. I excluded them from the assembly count and verified both sets on the real graph in scratch. The nine permanent Swift tests use production assembly, temporary GRDB, isolated defaults, an in-memory secure store, a disconnected path and a URL protocol that reports requests.

## Wiring and lifetimes checked

- **Read** all requested declarations in `AppModule`, `AppCoroutinesModule`, `AppPreferencesModule`, `AppReaderModule`, `AppTranslationModule`, `ReaderDisplayPreferencesModule`, both remote contribution modules, the module portions of `AppListsModule` and `AppLibraryTags`, `UnifiedReaderApp`, `KavitaSourceModule` and `GrimmorySourceModule`. Traced the shared database and DAOs, catalog aliases, reader, journal, progress, policy, probes, work coordinator, covers, queue, toasts, state services and both server wiring tables. No requested file was omitted. The APK updater and activity were excluded as directed.
- **Ran** both server accounts together from raw fixture field maps. Both were known at start. Each address adapter cleared only its own active URL, retained the fallback and credentials, and immediately updated the corresponding source flow. Checked the configured Keychain service on an empty-server graph without a system Keychain operation. Compared all 15 suite names and exercised navigation order, connected sources, theme, page visibility and color, translation, cold order and sync timestamps. The existing DeepL test read `deepl_key`.
- **Ran** a two-page PNG CBZ through the owner. The copy was under Documents, the composite source exposed two pages and returned metadata, and the shared store saved page index 1. A second graph on the same database restored the item and page. Deleting the import cleared its progress.
- **Read** `YabaiAppGraph.swift:72–97` and `AppCore/AppOwnerStartup.swift:13–26,46–96` against `AppViewModel.kt:94–115,884–963`. After RAR cleanup the graph launches catalog, lists, tags and recovery, then starts the owner. The owner registers checks, restores source/settings/browse/cold state, arranges the first progress seed and observations including pending sync, then launches capture, hydration and grid rebuilding. Swift adds an explicit application-scope recovery launch before the owner as requested. Kotlin reaches initialization through hydration (`AppStateHydrator.kt:17–22`) and store calls. The Swift hydrator still awaits the same guarded initializer (`AppStartupInitializer.swift:20–28`). Launch order does not guarantee completion order.
- **Ran** queue recovery and cancellation. An offline queued Kavita item paused. Marking the source reachable left the worker waiting on the disconnected monitor alongside the owner. Clearing the owner reduced subscriptions from two to one and list observation still worked. Cancelling the application took subscriptions and both tracked task counts to zero. The permanent tests also exercised concurrent starts, interrupted cancellation recovery, stale RAR cleanup and graph release.
- **Read only** for the iOS factory distinction. Kotlin creates separate journal decorators for EPUB and PDF (`AppReaderModule.kt:59–65,77–83`). Swift passes one decorator to both (`AppReaderModule.swift:36–37,46–54`). Its four fields are immutable references or callbacks (`AppCore/JournalRecordingAdapters.swift:6–18`), with the same backing reader and journal. I found no per-reader state or behavioral difference.
- **Boundaries and handoffs** — All 26 library and 12 test dependencies have corresponding imports and uses, including the conditional EPUB call. No Stump references, new package, other target edits or visibility changes appeared. The graph supplies the earlier service, list, tag, reader, paging, cover and translation dependencies. Mounting the root modifier, live theme, journal subscription, list effects, screens, scene handling and sync-settings projection remain with line 46. The Xcode shell, fonts and file-sharing keys remain with the shell.

## Verification and limits

Only `reviews/app-assembly.md` remains from this review. I removed `YabaiKit/Tests/YabaiAppTests/Slice45Review.swift`. I inspected `git status --short`, `git diff HEAD` and the untracked files. `git diff --check` exited 0 with no output. The only build warning was ZIPFoundation's existing watchOS deployment deprecation.

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests` with seven temporary checks ended with

```text
✔ Suite Slice45Review passed after 0.449 seconds.
✔ Test run with 16 tests in 2 suites passed after 0.450 seconds.
```

The same command after scratch removal exited 0 and ended with

```text
✔ Test emptyLibraryAndApplicationCancellation() passed after 0.323 seconds.
✔ Suite YabaiAppTests passed after 0.323 seconds.
✔ Test run with 9 tests in 1 suite passed after 0.323 seconds.
```

**Suggested plan entry** — Line 45 reviewed, pending construction and URL-rule ownership fixes and permanent contract coverage. Keep the in-process scheduler and startup RAR cleanup recorded. Background transfers remain open.

I did not run the full suite, Android/Hilt, the simulator or device, actual Keychain I/O, live servers, Readium, Apple model installation or background suspension. Kotlin results above come from source and test assertions. Scratch results are macOS observations.
