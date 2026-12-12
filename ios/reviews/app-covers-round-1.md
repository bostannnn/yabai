# Slice 31 — AppCore covers, fix round 1

## 1. Files changed

- In `YabaiKit/Sources/AppCore/`, changed `DownloadedRemoteCoverCacheBackfillSideEffect.swift`, `RemoteCoverController.swift`, `RemoteCoverPreloader.swift` and `AppCoverPreloadController.swift`.
- In `YabaiKit/Sources/FeatureLibraryCovers/`, added one package-visible batch operation to `VisibleLibraryCoverRegistry.swift`. The registry owns entry order and pending promotions.
- In `YabaiKit/Tests/AppCoreTests/`, added `DownloadedPdfCoverRendererTest.swift` and changed `DownloadedRemoteCoverCacheBackfillSideEffectTest.swift`, `AddedCoverCoordinationTest.swift` and `AppCoverPreloadControllerTest.swift`.
- Added this report, `reviews/app-covers-round-1.md`. The pre-existing manifest, DataLocal and DataRepository edits and both earlier reports are unchanged.

## 2. Kotlin coverage

Checked the four affected files in Android `app`, each named below, plus `feature:library-covers/VisibleLibraryCoverRegistry.kt`. Cross-checked the state aliases in `AppViewModelSupport.kt`, the shared `source:core` contracts in `RemoteCoverDataSource.kt`, `RemoteCoverVariants.kt`, `SourceCoverAccess.kt` and `SourceCoverRepository.kt`, and the five slice test suites. No requested Kotlin behavior was left out. No changes were needed to the source contracts or cache naming.

## 3. Findings and tests

All **28 of 28** Kotlin tests remain ported, none skipped. The slice keeps its 19 earlier Swift additions and gains 11 tests, for **58 cover tests**. The pre-fix AppCore run reproduced each requested finding. The batch comparison used temporary visit counting. The zero-page case protects existing behavior.

### Finding 1 · P1 — Full-bleed PDF covers

`DownloadedRemoteCoverCacheBackfillSideEffect.kt:225–253` fills the destination bitmap. The Swift renderer now explicitly scales the context to the output pixels before the natural-size page transform, following `FeatureReaderPDF/PdfReaderEntry.swift`. The cover retains its white background, 1200 px target, Float arithmetic and truncation.

`finding1FullBleedArtworkFillsEnlargedCover` checks the 900×1200 PNG from a red 600×800 pt page. Both (90, 600) and (898, 1198) failed the red check before the fix and pass now.

### Finding 4 · P2 — Effective crop and rotation

The same renderer sizes the rotated intersection of CropBox and MediaBox and draws with the crop transform. `finding4CropExcludesRedMargins` checks the review's 400×400 pt crop at (100, 200) on 600×800 media. The output is 1200×1200 with green samples near both edges and at one quarter of the middle row. `finding4RotatedCropIntersectsMediaAndTruncatesShortEdge` extends the crop past the media, rotates 90° and checks 1200×981 and two green corners. Both tests failed on size and pixels before the fix.

### Finding 6 · P3 — PDF open errors

PDFKit opens the document and supplies a CoreGraphics page reference. Open or first-page failures throw `CocoaError(.fileReadCorruptFile)`. A locked document throws `CocoaError(.fileReadNoPermission)`. An open document with no pages returns nil. The existing propagation through the backfiller and completion side effect matches `DownloadedRemoteCoverCacheBackfillSideEffect.kt:98–119,268–287` and needed no catch or fallback.

- `finding6LockedPdfThrows` verifies that the generated document is encrypted and locked. Previously the renderer returned nil.
- `finding6InvalidPdfThrowsThroughBackfillAndCompletion` checks a truncated catalog. Previously backfill returned false and completion succeeded. Immediate backfill and completion now throw. During a reader session, completion returns immediately and the deferred task throws after release, unregisters itself and leaves no cache file.
- `finding6OpenDocumentWithZeroPagesReturnsNil` uses an empty in-memory `PDFDocument()`. Closing an empty Quartz context produced a blank page. Both native openers rejected a file with an explicit empty page tree. The test verifies an already-open document, leaving the URL open-failure rule intact.

### Finding 2 · P2 — Batch removal

`RemoteCoverController.kt:210–273` defines the source and generation rules. Refresh, reset, clear and post-preload cleanup now select literal UTF-16 IDs in a single traversal of the ordered ownership map, retain ownership during the first reset phase, filter requests once and remove all matching registry entries in one ordered pass. Cancellations run after the old requests are detached. Nonce, version, source and completion checks are unchanged.

`finding2BatchRefreshRemovesOnlyOneSourceAndPreservesPendingVariants` registers 400 interleaved items, two variants per item, and refreshes 300. A temporary counter in the registry predicates recorded **300,600 visits before** and **800 after** for 800 entries. The old implementation failed the one-pass assertion. The counter was removed. The permanent test checks the surviving 200 entries in order, immediate and pending URIs, one generation tick and clearing the other source. No timing assertion.

### Finding 5 · P2 — Same-turn transitions

`AppCoverPreloadController.kt:65–239`, `RemoteCoverPreloader.kt:91–103` and `RemoteCoverController.kt:210–227` establish the first suspension points. Preload and retry now prepare targets and check eligibility synchronously. An offline or unavailable batch publishes initial progress, completes and clears source state before returning. Cancellation already updated state synchronously. Clear now invalidates URIs, cancels requests and advances generation before returning. A missing provider finishes immediately. The caller's scope owns warm-up, fetches and deletion. Reset cleanup and the second generation tick run in defer, including on failure or cancellation.

- `finding5SameTurnClear` previously saw generation 0 and the stale file. With deletion gated it now sees generation 1 and nil immediately, then 2 on completion.
- `finding5OfflineThenClear` previously dropped the clear. One offline EPUB now finishes with “Preloaded 0 covers.” and the following clear reaches generation 2.
- `finding5OfflineRetryCompletesBeforeCancel` previously displayed cancellation for a finished offline retry. It now preserves the completed state and makes no additional fetch.

### Test gap — Missing cover access

`noCoverAccessWithStoredDownloadSkipsRenderer` first failed both support checks with the old fixture. The download provider now matches the test item's source, with no corresponding access entry. Both support checks succeed, backfill returns false at the access guard and the renderer receives no request. The earlier local and missing-provider assertions remain.

## 4. Deviations and questions

Findings 3 and 7 remain as requested. Synchronous file metadata checks and the bracketed fallback query behavior are unchanged. `ServerBaseUrlValidation.swift` was untouched. The review's question about re-reading visible covers after bulk preload remains for screen wiring. No iOS-only APIs or new dependencies. No Android, device, simulator or full-suite run. DataLocal was unchanged in this round, so its conditional filter was omitted.

## 5. Commands and results

Used the existing package cache with the earlier report's process-local settings.

```sh
export GIT_ALLOW_PROTOCOL=file GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0=submodule.SQLiteCustom/src.update GIT_CONFIG_VALUE_0=none
export NSUnbufferedIO=YES
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` ran before, during and after the fixes. The initial result includes the unsuccessful empty-file fixture described above. The intermediate run after PDF and batch fixes isolated the remaining same-turn failures.

```text
✘ Test run with 192 tests in 26 suites failed after 0.497 seconds with 26 issues.
✘ Test run with 192 tests in 26 suites failed after 0.257 seconds with 9 issues.
```

Final AppCore output

```text
✔ Test finding4RotatedCropIntersectsMediaAndTruncatesShortEdge() passed after 0.248 seconds.
✔ Suite DownloadedPdfCoverRendererTest passed after 0.249 seconds.
✔ Test run with 192 tests in 26 suites passed after 0.249 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryCoversTests`

```text
✔ Test "Added: small source keeps its size and sampled large source fits its proportions" passed after 0.179 seconds.
✔ Suite LibraryCoverThumbnailGeneratorTest passed after 0.179 seconds.
✔ Test run with 32 tests in 6 suites passed after 0.179 seconds.
```

Both final commands exited 0. The pinned ZIPFoundation manifest emitted its existing watchOS v4 deprecation warning. Inspected `git status --short`, `git diff HEAD` and the untracked slice files separately. `git diff --check` exited 0 with no output. A separate trailing-whitespace scan of the changed Swift files and report returned no matches.

## 6. Suggested IOS_PORT_PLAN.md update

Line 31, fix round 1 complete pending reviewer verification. Findings 1, 2, 4, 5 and 6 and the missing-access test gap are addressed. Retain the 28 Kotlin ports and record 30 additional Swift tests. AppCore passed 192 tests and FeatureLibraryCovers passed 32. Keep findings 3 and 7 deferred and check visible-cover observation during screen wiring. No design-system change.
