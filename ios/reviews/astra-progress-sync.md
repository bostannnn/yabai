# iOS reading progress reliability

13 December 2026. Logic and regression tests only. No signing, UI, project, dependency or Android edits.

## Findings and changes

1. **Competing uploads.** Android `ProgressPushPlan.kt` lines 34–44 and the previous Swift loop both selected all unsent rows up front. A catalog upload and a reader exit could send the same book twice or let page 4 arrive after page 7. `AppCore/ProgressPushPlan.swift` now serializes each book through settlement, checks the selected snapshot again and releases the lock on cancellation. Both sources also recheck immediately before a mutating request, including an unread reset. The server comparison and two-minute pending clock tolerance remain intact.
2. **Late remote responses.** Android `KavitaProgressSyncService.kt` line 42 and `GrimmoryProgressSyncService.kt` line 41 read local state after the request. An old unread response could clear a position that became clean during that request. `ReaderSessionProgressStoreAdapter.forRemotePull()` captures the pre-request state for single-book and catalog reads, including Kavita fast sync. `RoomReaderSessionStore.applyPulledProgress` compares and applies under the reader write lock, including the initially absent case. Test stores use a checked fallback.
3. **Reset during hydration.** Android `RoomReaderSessionStore.kt` lines 328–340 filters deleted books only. Reading SQLite before a pending reset deletion persisted could restore the old position and write it back. The Swift store tracks cleared positions separately until a new local save or accepted server update. Reader settings survive.
4. **Stranded uploads.** Android `AppRemoteArtifactAutoFlushPolicy.kt` lines 72–82 checks eligibility only on input changes. A final edit inside 15 seconds or reconnection inside 60 seconds could wait indefinitely. The observer now reschedules the next eligible check under the current generation. A new observation supersedes the timer, offline sources wait for connectivity, and a successful unchanged fingerprint schedules nothing. Startup already records the selected keys on the shared policy. The completion callback no longer guesses those keys from newer edits as in `AppPendingProgressFlushCoordinator.kt` line 177.

These differences from Android are deliberate. The port plan should record the concurrency and retry fixes alongside slices 29, 34, 40 and 41.

## Files and checks

- `Sources/AppCore/` changed the three files named above plus `AppPendingProgressFlushCoordinator.swift`, `PendingProgressObservation.swift` and `AppRemoteArtifactAutoFlushPolicy.swift`.
- `Sources/AppKavita/` and `Sources/AppGrimmory/` changed the corresponding `CatalogSyncService`, `ProgressSyncService` and `ProgressSyncSupport` Swift files.
- Nine new Swift tests across `Tests/AppCoreTests/ProgressSyncReliabilityTests.swift`, `Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift` and `Tests/AppGrimmoryTests/GrimmoryProgressSyncServiceTest.swift`. `Tests/AppCoreTests/PendingSyncTestSupport.swift` records delayed retries separately from debounce windows. Existing mappings for the six directly relevant Kotlin suites (64 tests) remain in place. No tests removed or disabled.
- `git diff --check` exited cleanly. The coordinating session owns the shared Swift package build and test run.

## Residual risks

The checks use in-memory SQLite, virtual time and fake server APIs. Real-device suspension, live account switches and server-side behavior after a timeout remain unverified. A server may commit a request whose acknowledgement never arrives. Per-process serialization cannot guarantee exactly-once delivery after such an error or a crash. A reply received after a concurrent local change is ignored until the next sync. The original conflict rules for genuinely newer remote copies remain unchanged.
