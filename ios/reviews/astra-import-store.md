# Local import reliability

## Changes in DataLocal

- `LocalDocumentImportCopy.swift` coordinates scoped or ubiquitous provider reads with `NSFileCoordinator` while access is held. Copy, provider and install errors propagate. Plain missing files and rejected content still return nil. `LocalDocumentImportProbe.swift` no longer logs document names, URLs or raw error text.
- The copy stays staged through identity resolution. Equal bytes under an existing name or numbered sibling reuse that file, even after deleting an earlier sibling. A new copy is installed without replacing an existing file. A failed write removes the new copy if its inode still matches. `LocalCoverCache.swift` keeps the old cover until commit and discards a newly generated cover on rollback.
- `LocalDocumentRepository.swift` serializes hydration with mutations to prevent a stale snapshot reviving a deletion. `LocalDocumentStore.swift` checks cancellation before writes. After a successful DAO return, it publishes the committed state and runs callbacks before throwing for cancellation. `LocalDocumentSupport.swift` adds a forwarding `removeById(itemId:onCommitted:)` overload. `ImportedItemDeletionService.swift` clears the reader session on commitment, including late cancellation. Removal unlinks a single path and cannot recursively delete a replacement folder.

## Android comparison and plan

Android probes a URI and releases its permission on removal (`LocalDocumentImportProbe.kt:22`, `LocalDocumentRepository.kt:74–114`). iOS owns the Files copy. Android replaces a cover immediately (`LocalCoverCache.kt:127`), publishes after returning from the I/O dispatcher (`LocalDocumentStore.kt:53–68`) and clears the session after removal returns (`ImportedItemDeletionService.kt:28`). Record the deliberate iOS commit ordering above in slice 27. The existing collision-ID and damaged-metadata recovery changes remain in place.

## Checks and limitations

The original 29 Kotlin test ports and one Android-only content-URI cache skip are unchanged. `FixRound1Tests.swift` still expects cancellation in both post-commit cases, now with the committed snapshot. `ImportedItemDeletionServiceTest.swift` shares its session spy. Seven new tests in `LocalImportTransactionTests.swift` cover rejected writes and retry, reimport rollback, staging errors, post-commit callbacks, numbered copies and offline SQLite reopen, hydration overlap and replacement-directory safety.

`swiftc -frontend -parse` and `git diff --check` passed. The first coordinated kit run caught Cocoa error 260 for a missing temporary file. The temporary-file preflight restored the nil result. The rerun in `transfer-verified.log` includes the seven new cases, the existing missing-file check and the Android-only skip. The DataLocal bundle ended with `Test run with 63 tests in 9 suites passed after 2.583 seconds.`

SQLite and Files have no shared crash transaction. A forced exit between file installation and commit or a failed unlink can leave an orphan. Numbered duplicates require a directory listing and matching-file comparisons. Synchronous provider access or copying can delay cancellation until the operation returns. Test iCloud and third-party providers, real disk exhaustion, external edits and forced termination on device. No device or account was used here.
