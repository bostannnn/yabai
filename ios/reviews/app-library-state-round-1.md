# Slice 33 · Library state and paging · Fix round 1

All four requested changes are in place. The AppCore filter passed all 302 tests. CoreCommon passed 17 of 18 in the sandbox. Its only failure was the documented UserDefaults commit check.

## 1. Files and fixes

Paths below are relative to `YabaiKit/`. This report is the only new file for this round.

### P1 · Cached grid after a reader visit

- `Sources/AppCore/LibraryGridPagingCache.swift` now registers one database observation per source generation before loading its first page. The view scope owns it. The first committed write ends that observation and leaves a pending invalidation for the window. Each screen gets its initial event followed by any pending invalidation. The window then builds a fresh source. Changing the key or cancelling the owner still stops the work. Neither FeatureLibrary nor CoreDatabase changed.
- `Tests/AppCoreTests/LibraryGridPagingCacheTest.swift` adds `p1CachedGridDuringReaderPicksUpGapWriteAndLaterLiveWrite`. With in-memory GRDB it loads Dune, cancels and joins the screen, writes Foundation, observes the same window again and checks Foundation before a live write of Solaris. The original implementation timed out on the return. The fixed version shows both replacements.
- `p1CachedGridWithoutGapWriteKeepsLoadedPages` passed before and after the fix. Returning without a write keeps both pages and the revision. A tile request then appends a third page with just one revision increase.

### P2 · Equal AppUiState values hash equally

- `Sources/AppCore/AppUiState.swift` now hashes all 51 equality fields in order. String comparisons use the corresponding UTF-16 keys, including map values and ordered ID arrays. Map hashes remain independent of insertion order. Both catalog tokens stay in the scheduling signatures only.
- `Tests/AppCoreTests/AppLibraryEdgeCasesAddedTest.swift` adds `p2HashAfterEquivalentCatalogRebuildIgnoresSchedulingIdentity`. Rebuilding items and libraries separately produced two hash mismatches before the fix. Both copies now compare equal, hash equally and resolve in a Set while changing the derived signature. The test also reverses search-map insertion order. The existing fresh-snapshot test now checks the derived signature as well as the shelves signature.

### P3 · Restore into an already cancelled scope

- `Sources/CoreCommon/TaskScope.swift` exposes the existing cancellation bit through a package-only, locked getter. `Sources/AppCore/AppColdStartLibraryViewCoordinator.swift` checks it before reading the saved order. Publication remains synchronous for a live owner, and the seed still checks cancellation in the launched task.
- `Tests/AppCoreTests/AppLibraryCoordinationAddedTest.swift` adds `p3CancelledRestoreSkipsReadPublicationAndSeed`. The cancelled Grimmory case previously read once and published once. It now has zero reads, publications and seeds. A live scope sees the saved ID before the method returns and seeds it after the scope drains.

### Progress-only observation

- `Tests/AppCoreTests/ObserveAppCatalogSnapshotsUseCaseTest.swift` strengthens `progressChangesDoNotRebuildCatalogSnapshotsEvenAfterThemeEmission`. After the page-4 update, the paper theme is the only allowed emission. The test keeps collecting for 100 ms beyond its delivery, stops the producer, drains the scope and counts all buffered values through termination. It requires zero additional snapshots and zero download scans.
- I temporarily wrapped the stream in a test producer gated until the paper snapshot was received. The old check passed despite the extra snapshot. The strengthened check failed on `additionalEmissions == 0`. I removed the producer before running the final filters. Production snapshot observation is unchanged.

## 2. Kotlin coverage

Checked the relevant paths in `LibraryGridPagingCache.kt`, `RemoteCatalogRepositories.kt`, `AppUiState.kt`, `AppLibraryStateRecomputeCoordinator.kt`, `AppColdStartLibraryViewCoordinator.kt` and `ObserveAppCatalogSnapshotsUseCase.kt`, plus the paging and observation tests. No Kotlin file was changed or omitted from the requested fixes. The rest of the original 24-file scope was outside this round.

## 3. Tests

All 58 Kotlin cases in 11 suites remain represented, with zero skipped or deferred. Four new Swift cases bring slice 33 to 24 additional tests. The progress and fresh-snapshot assertions were strengthened in existing cases. No dependency, fixture, screen or iOS-only API changes.

## 4. Deviations and questions

The progress test uses a bounded observation interval because the Swift harness lacks Kotlin's virtual dispatcher. The database watch records the first write while away and reloads on observation, so it does no page reads for a hidden screen. The eager recompute adaptation remains accepted. The composite hydration order and possible loss of a series selection remain open for Android comparison. I did not run Android, the simulator or the full package suite.

## 5. Verification

Inspected the working tree with `git status --short`, `git diff HEAD`, `rg`, `cat` and `sed`. A read-only Python comparison checked equality field order and Kotlin test names. `git diff --check` exited 0 with no output.

```text
51 fields match equality order, both identities excluded
58 Kotlin cases matched in 11 suites
No trailing whitespace in edited untracked Swift files
```

Before the fixes, `scripts/kit-test.sh --disable-automatic-resolution --filter 'p1CachedGrid|p2HashAfterEquivalentCatalog|p3CancelledRestore'` exited 1.

```text
✘ Test run with 4 tests in 3 suites failed after 5.033 seconds with 7 issues.
```

With the temporary extra producer, `scripts/kit-test.sh --disable-automatic-resolution --filter progressChangesDoNotRebuildCatalogSnapshots` first exited 0 with the old check and then exited 1 with the stronger check.

```text
✔ Test run with 1 test in 1 suite passed after 0.005 seconds.
✘ Test run with 1 test in 1 suite failed after 0.108 seconds with 1 issue.
```

After correcting a missing explicit source capture in the paging adapter, `scripts/kit-test.sh --disable-automatic-resolution --filter 'p1CachedGrid|p2HashAfterEquivalentCatalog|p3CancelledRestore|progressChangesDoNotRebuildCatalogSnapshots|LibraryGridPagingCacheTest'` exited 0.

```text
✔ Test run with 7 tests in 4 suites passed after 0.127 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` exited 0.

```text
✔ Suite DownloadedPdfCoverRendererTest passed after 0.203 seconds.
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.261 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.263 seconds.
✔ Test run with 302 tests in 48 suites passed after 0.264 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests` exited 1. Only `LibraryPreferencesAdditionsTest.swift:86` failed on the startup batch commit result. This matches the sandbox restriction on `UserDefaults.synchronize()` documented in AGENTS.md. The outside-sandbox retry did not execute because the approval request failed.

```text
✘ Suite LibraryPreferencesAdditionsTest failed after 0.134 seconds with 1 issue.
✘ Test run with 18 tests in 4 suites failed after 0.135 seconds with 1 issue.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter TaskScopeTests` exited 0.

```text
✔ Suite TaskScopeTests passed after 0.001 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.001 seconds.
```

## 6. Suggested IOS_PORT_PLAN.md update

Record slice 33 round 1 ready for reviewer verification. Cached-generation invalidation, value hashing, cancelled restore and progress emission coverage are fixed. Record 58 ported and 24 additional tests, 302 passing in AppCore and the package-only TaskScope cancellation getter. Verify the CoreCommon preferences case outside the sandbox. Keep the composite hydration question for Android comparison and lines 35/38. No change to the eager recompute adaptation.
