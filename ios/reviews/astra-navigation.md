# iOS navigation reliability

The changes stay in `YabaiKit/Sources/YabaiApp`. AppCore already exposes the selected source, series and tab. SwiftUI owns the timing of the callbacks that consume them.

- **Search and tabs.** A second query followed by Submit before the next observation could open the first query’s top result. A pending Show All could also take the user back to Library after switching tabs. `LibrarySearchPanelHost.swift` lines 27–131 refresh the visible query immediately, check the panel and origin before dispatching actions, and keep Journal and Settings previews local until the user applies them. `UnifiedReaderScaffold.swift` and the native binding in `LibrarySearchPanelHost.swift` lines 7–25 clear the shelf query on exit and ignore retired field edits, including after reopening the same shelf. Compare `LibrarySearchPanelHost.kt` lines 55–85. Android has a Library overlay. The iPhone uses a search tab.
- **Deferred Back.** A queued series pop could close a newer series. `LibraryRoute.swift` lines 229–242 recheck tab, source, series and reader state on the main actor immediately before dispatch. Android invokes Back directly in `UnifiedReaderScaffold.kt` line 674 and `AppReaderCoordinator.kt` lines 292–317.
- **Book sheets and restoration.** A missing book could arrive after a source change and open over another library through the combined catalog. `LibraryBookPageHost.swift` lines 7–44 and `LibraryRoute.swift` line 63 bind the request to its source and reject superseded routes. `LibrarySceneStorage.swift` lines 32–70 skips restored presentations over a reader, another book request or Downloads. Android queues an ID and clears it outside Library in `UnifiedReaderScaffold.kt` lines 188–190, 536–540, 555–559 and 770–774, then resolves it in `LibraryRoute.kt` lines 135–141. The iOS source check is stricter. The existing nested Downloads sheet remains in place.

## Verification

`YabaiKit/Tests/YabaiAppTests/NavigationReliabilityTests.swift` adds seven Swift cases. The Downloads fixture in `AppFrameTests.swift` now specifies the requested source. Existing ports of the two Kotlin header and five transition cases remain intact. No Kotlin tests added, weakened or skipped.

`swiftc -frontend -parse` on all seven Swift files and `git diff --check` on the tracked edits exited 0 without diagnostics. The coordinating session owns the shared kit run.

No new iOS-only APIs. Native tab animations, interactive edge swipes, keyboard dismissal, sheet stacking and actual process restoration need phone verification. No simulator, device, live server or Android runtime checks in this pass. Record the callback guards and the stricter source check in the port plan after integration.
