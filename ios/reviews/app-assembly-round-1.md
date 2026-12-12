# Slice 45 · App dependency assembly · Round 1

Findings 2 and 3 are fixed. Both requested Mac filters passed. Finding 1 required a correction to the startup description only.

## 1. Files created or changed

| Path under ios/ | Round change |
|---|---|
| `YabaiKit/Sources/AppCore/ReaderDocumentResolver.swift` | Added the package-visible, source-neutral document resolver. |
| `YabaiKit/Sources/YabaiApp/AppReaderModule.swift` | Bound the resolver method for both book factories. |
| `YabaiKit/Sources/YabaiApp/RemoteSourceContributionsModule.swift` | Extracted the ordering step used by `inSourceOrder` so tests can supply ordered pairs. |
| `YabaiKit/Tests/AppCoreTests/ReaderDocumentResolverTest.swift` | Added three tests for finding 2. |
| `YabaiKit/Tests/YabaiAppTests/YabaiAppTests.swift` | Shared the offline graph setup, cancellation and memory-backed credentials with the new suites. |
| `YabaiKit/Tests/YabaiAppTests/RemoteSourceAssemblyTest.swift` | Added three provider tests. |
| `YabaiKit/Tests/YabaiAppTests/RemoteSourceContributionsContractTest.swift` | Added five keyed contribution tests. |
| `YabaiKit/Tests/YabaiAppTests/RemoteSourcesContractTest.swift` | Added three source and capability tests. |
| `reviews/app-assembly-round-1.md` | Added this report. |

The existing manifest change belongs to the initial slice. This round left it and both earlier reports untouched.

## 2. Findings and Kotlin coverage

### Finding 1 · Startup clarification

Construction starts the preference stores’ own collectors, the comics adapter’s collectors and the scope cancellation bridge. The settings collector can update the startup cache before `start()`. This matches the eager Android stores once Hilt constructs them (`AppPreferencesModule.kt:40–46`, `SettingsPreferencesStore.kt:80–90`, `ComicsReaderSessionAdapter.kt:43,55,73`). After archive cleanup, `start()` launches the app’s catalog, list and tag observers, starts initialization and calls `owner.start()`. No constructor or startup change and no zero-task assertion were requested.

### Finding 2 · Document selection

`ReaderDocumentResolver.resolve(item:)` owns both copies of the rule in `AppReaderModule.kt:67–73,85–91`. It asks `LocalDocumentDataSource` first, then calls `storedDocumentUri` on the first supporting download selected by `downloadDataSourceFor`. Only a miss reaches the item source’s `SourceDocumentReadCache`. The app passes the bound method to EPUB and PDF. Access decisions and preparation stay with their existing owners.

### Finding 3 · Assembly contracts

The three suites below cover `RemoteSourceContributionsModule.kt`, `EmptyRemoteSourceContributionsModule.kt`, the list provider in `AppListsModule.kt`, the address reset in `AppNetworkChangeCoordinator.kt` and `RemoteServerAddressPreference.kt`, and the contributions in `KavitaSourceModule.kt` and `GrimmorySourceModule.kt`. The real offline graph supplies the sources that Kotlin’s `RemoteSourceTestFixture.kt` constructs. No requested file or case was left out.

## 3. Tests

The three requested Kotlin files contain **11 tests**. All 11 were ported under their original display names, including both capability tests. Zero skipped. The nine existing app tests remain. Three Swift resolver tests were added.

### Finding 2 · ReaderDocumentResolverTest

- `offlineGrimmoryPDFResolvesNothingThenReadCacheThenStoredDownload` uses offline contract doubles with temporary PDF files. It checks nil, cache only, then download with both files present. An unsupported source is skipped and the cache receives only the first two lookups.
- `onlyFirstSupportingDownloadIsConsultedBeforeReadCache` checks that a miss at the first supporting source cannot select a later source’s stored file.
- `importedLocalCBZResolvesToImportBeforeDownloadOrCache` imports a two-page archive through `LocalDocumentRepository` with an in-memory database. Its Documents copy wins over competing provider URLs and the cache sees no lookup.

### Finding 3 · Kotlin cases and Swift assertions

| Suite and original test name | Evidence on the real graph |
|---|---|
| RemoteSourceAssemblyTest · health checks keep the existing order regardless of map iteration order | `KeyValuePairs` guarantees Grimmory first. The production ordering function returns Kavita first for health checks, downloads, progress syncs and journal pushers. The list provider also returns the two Kavita stores first. |
| RemoteSourceAssemblyTest · absent source contributions assemble empty collections | With neither server enabled, all four ordered projections and the assembled shelf list are empty. |
| RemoteSourceAssemblyTest · address preferences run only when requested and in existing source order | Seed both accounts with active backups. Recording delegates wrap the graph’s adapters in reverse insertion order. No early calls or session changes occur. A reset calls Kavita then Grimmory and clears only the active URLs in both source flows. An empty reset adds no calls. |
| RemoteSourceContributionsContractTest · every server contributes its cover and connectivity implementations | Check exact keys, concrete cover repositories, cover access, health checks, typed address adapters and their server-specific Keychain stores. |
| RemoteSourceContributionsContractTest · every server contributes downloads and progress but only journal servers contribute pushers | Check exact keys and both concrete content repositories, progress services and journal pushers. |
| RemoteSourceContributionsContractTest · reader contributions preserve each server's implemented subset | Check Kavita-only pages, both concrete description sources and the Grimmory-only read cache. |
| RemoteSourceContributionsContractTest · list contributions retain their server and client order | Check both keys, two Room stores each, shared database identity through the DAOs and actual client types in order. Reading lists precede collections and magic shelves precede shelves. Check the flattened kinds too. |
| RemoteSourceContributionsContractTest · all contribution maps have empty multibinding declarations | Check each of the twelve typed maps directly on the no-server graph. |
| RemoteSourcesContractTest · Hilt binds exactly one matching implementation for every remote source | Compare map and coordinator keys with every nonlocal enum case, check uniqueness in the ordered pairs, both concrete source classes and each source’s own key. |
| RemoteSourcesContractTest · Kavita capabilities match its implemented adapters | Compare the graph source’s entire capability set with the nine explicit Kotlin values. |
| RemoteSourcesContractTest · Grimmory capabilities include selective history refresh and magic shelves | Compare the graph source’s entire capability set with the six explicit Kotlin values. |

## 4. Deviations and questions

No intended behavior change or open question for this round. Swift checks assembled values in place of JVM annotations. Only the private credential store, shelf client and DAO fields need Swift `Mirror` to inspect the actual objects without widening kit visibility. Renaming those fields would require updating the tests.

No new iOS-only API. The existing conditional `epubReaderFactory` call was checked by reading. The Mac tests exercise the shared provider. No simulator, device, Android build, live server, system Keychain or full-suite run.

## 5. Commands and final output

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests` exited 0.

```text
✔ Test readerAndLibraryProvidersUseSharedStores() passed after 0.328 seconds.
✔ Test emptyLibraryAndApplicationCancellation() passed after 0.346 seconds.
✔ Suite YabaiAppTests passed after 0.346 seconds.
✔ Test run with 20 tests in 4 suites passed after 0.347 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` exited 0.

```text
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 0.943 seconds.
✔ Suite ListsRouteAddedTest passed after 0.946 seconds.
✔ Test run with 520 tests in 82 suites passed after 0.947 seconds.
```

Both builds emitted the existing ZIPFoundation watchOS v4 deprecation warning. `git diff --check` exited 0 with no output. A local Python comparison of Kotlin backtick names with Swift Testing display names returned

```text
RemoteSourceAssemblyTest 3 matching test names
RemoteSourceContributionsContractTest 5 matching test names
RemoteSourcesContractTest 3 matching test names
```

## 6. Suggested IOS_PORT_PLAN.md entry

Line 45 round 1 complete, ready for reviewer verification. AppCore owns book file selection. The app supplies the resolver to both book factories. Construction starts the stores’ eager collectors. Explicit startup starts app observers and the owner. All 11 post-refactor contract cases are ported. Mac filters passed with 20 YabaiAppTests and 520 AppCoreTests. Keep the existing line 46 and device handoffs.
