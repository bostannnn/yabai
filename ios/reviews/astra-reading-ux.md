# Library and reading experience on iPhone

Three GPT-6.3 Astra sessions worked on thumbnail delivery, vertical EPUB reading and type size. The coordinating session handled deep library paging, the simulator scenario and integration. The working checkout is slice 73 at `eaa967d3` with the earlier five data integrity fixes. The patches target `ios-port` at `0bfdd450`. No Android changes, new packages or signing changes.

## What changed

- **Library.** [Thumbnail delivery](astra-scrolling.md) uses in-memory display hints, validates files away from the main actor and publishes only waiting covers when a scroll stops. `FeatureLibrary/LibraryGridPagingWindow.swift` caches a snapshot until a successful page change, keeps the count and finds tiles by binary search. Interior tile hints avoid launching a task or toggling loading state. `LibraryScreenState.swift` skips building selection arrays and sets while browsing. `YabaiApp/LibraryScreenBinding.swift` still receives a signal to seed late pages in Add books. Compare `LibraryScreen.kt` lines 249, 348–366, 410 and 617. The visible order, placeholder policy and active selection rules are unchanged. `LibraryScrollWorkTests.swift` adds two checks including a 2,400-book catalog. No prior tests were removed.
- **EPUB Scroll.** [Continuous reading](astra-continuous.md) joins neighboring resources in one native scroll view, with bounded Readium WebViews. It applies to reflowable books with horizontal lines of text. Fixed layout and vertical writing retain the existing navigator. The final implementation exposes the resource identifier on the scroll view itself. It keeps the original paginated callback and chrome hierarchy. The unfinished slice 74 pagination filter and accessibility wrappers are excluded. Font styling applies to preloaded web views as well as the current one.
- **Text size.** [Custom typography](astra-size.md) uses five percentage points per tap across 80–240%. The existing per-book setting persists 105%. Book’s own still respects the publisher.
- **UI regression.** `YabaiUITests/W13ContinuousReaderTests.swift` uses the existing synthetic library on a clean simulator. The opt-in `-YabaiShortEpubChapter` fixture in `YabaiApp/SyntheticReaderBooks.swift` shortens chapter four only in this scenario. Check 100 → 105 → 110 → 105, go back one resource by dragging, continue to chapter five past the short chapter, then leave, relaunch and reopen. Validate the chapter and size after relaunch.

## Integration and remaining checks

The incremental patch assumes the previous five fixes are present. The combined patch contains both rounds of iOS code, tests and reports, and leaves plan integration separate. Apply only one. Reconcile `EpubNavigatorSurface+Readium.swift` if Claude’s separate pagination work lands later. The previous report covers the earlier five fixes. The plan should retain physical-device acceptance checks for all three changes.

Use a Release build on iPhone to measure late frames with real covers and to check WebKit scrolling, type reflow, transitions between modes, links, notes and VoiceOver. The Mac tests cover layout and state. A very fast flick can reach the limit of loaded content, and selected text cannot span separate web views.

## Verification on 13 December 2026

**723 tests passed, 5 skipped, 0 failed** in seven targeted Mac test bundles. Skips were the Android activity case, two device-only layout checks and two opt-in benchmarks. The iOS-specific EPUB source type-checked with Swift 6 against the iPhone Simulator SDK and the cached Readium modules. The new UI test and WalkSupport type-checked separately. Neither the simulator test nor an iPhone run was executed.

| Debug operation | Earlier review, two runs | Final run |
| --- | ---: | ---: |
| Paging window change with 960 books, selection closed | 14.5–23.8 ms | 0.0034 ms |
| Scroll start and stop with 2,190 retained covers and no pending updates | 2.08–5.13 ms | 0.00031 ms |

These timings are isolated Mac measurements under varying host load. The paging probe averaged 20 calls per size. Cover measurements used 20 pairs per size in the earlier review and 1,000 in this run. They show removal of work proportional to the retained collection. They do not measure screen refresh or frame hitches.

```sh
ios/scripts/kit-test.sh -j 4 --disable-automatic-resolution --filter 'FeatureLibraryTests|FeatureLibraryCoversTests|RemoteCoverControllerTest|AddedCoverCoordinationTest|SourceCoverRepositoryTest|CoverScrolling|AppViewModelLibraryTest|FeatureReaderEPUBTests|AppListsHostsTests|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest|ReaderWriteRecoveryTests|ReaderPersistenceAddedTest|RoomReaderSessionStoreTest'
```

```text
✔ Test run with 9 tests in 3 suites passed after 0.729 seconds.
✔ Test run with 25 tests in 1 suite passed after 7.780 seconds.
✔ Test run with 176 tests in 31 suites passed after 1.271 seconds.
✔ Test run with 385 tests in 74 suites passed after 13.462 seconds.
✔ Test run with 34 tests in 6 suites passed after 0.509 seconds.
✔ Test run with 46 tests in 1 suite passed after 1.525 seconds.
✔ Test run with 53 tests in 6 suites passed after 0.146 seconds.
```

`git diff --check` passed. The combined patch passed `git apply --check` against the port at `0bfdd450` and the separate slice 76 checkout. The incremental patch passed against the port with the earlier iOS changes applied. This checks integration at the source level only.
