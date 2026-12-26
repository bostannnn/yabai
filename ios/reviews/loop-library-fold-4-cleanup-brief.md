# Brief 4 of 4: what the new Library replaces goes (iPhone, slice 3 of the Library plan)

For a fresh Codex session, after [part 3](loop-library-fold-3-page-brief.md) has been looked at on a simulator. Nothing on the screen changes any more. The app is released after this part, so it all goes at once.

**Rules.** Those of part 1. Delete with care: before each file, search the sources and the tests for its names, and say in the report what stayed and who uses it.

## 1. The shelves

- `FeatureLibraryShelves`: the zone, the slot, the sections, the cards, the placeholders, the preview's preloading, and the whole browser behind See all (`LibraryShelfBrowser*`, `LibraryShelfItems*`),
  with their `+Views` files. What stays: `LibraryShelvesState`, `LibraryShelvesStateComputer`, `LibraryPileEntries`, the performance log, and only the texts that somebody still shows.
- `recentlyFinished` goes from the state and the computer: finished books live in the list Finished. Check first that nothing else reads it (`allItems()` feeds the badges and the preloading: the pile's books and their series must still be in it).
  Android keeps it for its tablet until slice 4; write that into the state's test as the one difference.
- `YabaiApp`: `showShelf`, `closeShelf`, `browser`, `savedBrowser`, `LibraryScreenKey.shelves`, the second `navigationDestination` in `LibraryRoute.swift`; `searchingShelves` and its uses in
  `UnifiedReaderScaffold.swift` and `LibrarySearchPanelHost.swift`; `homeShelf` and `shelf` in `LibrarySceneStorage.swift`. **A scene saved by the version before must still open:** a test
  decodes one that has both fields and restores the rest.
- Saved choices of the old shelf in the preferences are left where they are and never read.

## 2. The old card

- `LoopReadingCard.swift`, `ReadingHeader.swift`, `LoopShelfToggle`, "Hide Continue reading" in More, and in `YabaiUI` what only they used (`LoopReadingJacket`, `LoopAmbientField`, `loopReadingPane`, members of
  `LoopReadingLayout`). `LoopLight.Panel` and `loopAmbientActive` are the Journal's: they stay.
- **Stays until slice 5:** `LibraryReadingCard` with `LibrarySeriesReadingCard`, the card on the page of a series, and its model and texts.

## 3. The trial

`LoopFoldTrial.swift`, `LoopFoldTrialBehind.swift`, `LoopFoldTrialPage.swift`, their hook in `YabaiRoot.swift`, `YABAI_FOLD_TRIAL`, `YabaiUITests/LoopFoldTrialTests.swift`. Only once I have said in the prompt that the owner's trials
of the movement are over; otherwise leave them and say so. `LoopPileGallery.swift` stays.

## 4. Tests

- Tests of what is gone are deleted with it. Tests that used it to look at something else (`LibraryScreens3Round2Tests`, `LoopConnectivityReviewTests`, `NavigationReliabilityTests`, `AppFrameRoundOneTests`,
  `SyntheticLibrarySeederTests`, `LoopListsReviewTests`, `LibraryCardAccessibilityTests`, `LibraryToolbarTests`) keep their question and get the new page. No test is weakened to pass.
- `YabaiUITests` name the old pieces in about a dozen files (`Hide shelves`, `Show shelves`, `Continue reading`, `See all`, the tabs `In progress`, `Up next`, `Finished`). Change them so that they compile and ask for what is there now,
  by the identifiers of part 3. You can't run them and I run them only before a version: list the ones you changed.
- The ratchets of `AppLayoutRuleTest`, `AppWeightRuleTest` and `DesignSystemRuleTest` may only go down; lower their baselines by what is gone.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh`, the whole package once, on the final code.

**Report** in `reviews/loop-library-fold-4-cleanup-swift.md`, short: files and lines gone, what stayed and why, the app tests that changed, questions, the last lines of the run.
