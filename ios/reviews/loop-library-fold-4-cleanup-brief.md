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

## 3. The trial, and the swipes that weren't chosen

The owner tried the movement on their iPhone and chose the swipe **Throw** (27 December 2026). Nobody needs another trial build.

- `LoopFoldTrial.swift`, `LoopFoldTrialBehind.swift`, their hook in `YabaiRoot.swift`, `YABAI_FOLD_TRIAL`, `YabaiUITests/LoopFoldTrialTests.swift` go. `LoopPileGallery.swift` stays.
- In `YabaiUI` one swipe is left. `AppCoverPileSwipe` and `.standard`, `AppCoverPileState.swipe`, `drag(_:)`, `release(speed:flick:)`, `held`, `dragging`, `pileGoal`, `pileDragged`, the old step in `PileSwipe`, and `AppMotion.coverTurn` if nobody else
  uses it, go. `PileLanding.gentle` is no longer optional.
- **No value of Throw changes**, not even by rounding: Android has the same ones. `AppCoverPileSwipeTest` keeps its cases for Throw, the ones that only asked about Deck go, and tests that moved the pile with `drag` move it with `take` and `pull`.

**One thing changes: a tap that catches a throw opens nothing.** As on Android (`git show 3e0cd9ed:core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppCoverPileState.kt`, `isUnderWay`, used in `AppCoverPileSwipe.kt`).

- `AppCoverPileState.isUnderWay`: the pile moves by itself, no finger holds it, and it is more than 0.05 of a book from its goal. Package visible, not for a view's body.
- It is asked **when the finger comes down**, not when it lifts: `PileTap.begin` in `LoopPileControls.swift` keeps the answer, and the front cover, its words, a cover beside it and the ⋯ do nothing for such a touch. The pile goes on to its book.
- It takes the place of `!page.pile.isMoving` in `LibraryPileWindow`: that also refused a tap in the long, invisible end of a landing.
- VoiceOver's and the keyboard's actions are not touches and don't ask.
- Unit tests: under way right after a throw and half way; not at rest, not with a finger on it, not within 0.05 of the goal though `isMoving` is still true; and a touch that began under way and lifts at rest does nothing.

## 4. The two layers, for any page with books

The page of a list gets the same pile and the same fold next, written by another session in `FeatureLists`, which already depends on `FeatureLibrary`. Today the layer, the words, the bar, the heading, the metrics and
`LibraryFoldState` know nothing of the Library; the list does. Split it, without a change on the screen:

- **The fold's own scrolling** leaves `LibraryScrollTracking`: the position into `LibraryFoldState`, the rest after a finger or an interrupted animation, holding and letting go, opening, bringing the list up, `trip` and `phase`. It is a
  package modifier with a fold, a range, `beside` and `held`, and no `LibraryScreenState`. Row restoring, reports, letters and the dock stay in the Library's modifier, which uses it. There is still one `ScrollPosition` and one position.
- **The list** (window, pinned heading, rows, ground, foot, snap) is a package view that gets its heading and its rows as view builders. `LibraryFoldList` is the Library's use of it. **The pane** keeps to the Library for now.
- `LibraryPileWindow` asks for a closure for "Book actions" in place of `LibraryScreenState?`.
- Everything another feature needs is `package`; `LibraryFoldPage` can be filled from any `[ReadableItem]` with progress (a pile without shelves: `LibraryPileEntry` with no series). One test builds a page that way in a hosted view: twelve books,
  its own heading, its own rows, folds and opens.
- No new abstraction beyond these: no protocol, no type for a page that doesn't exist yet.

## 5. Tests

- Tests of what is gone are deleted with it. Tests that used it to look at something else (`LibraryScreens3Round2Tests`, `LoopConnectivityReviewTests`, `NavigationReliabilityTests`, `AppFrameRoundOneTests`,
  `SyntheticLibrarySeederTests`, `LoopListsReviewTests`, `LibraryCardAccessibilityTests`, `LibraryToolbarTests`) keep their question and get the new page. No test is weakened to pass.
- `YabaiUITests` name the old pieces in about a dozen files (`Hide shelves`, `Show shelves`, `Continue reading`, `See all`, the tabs `In progress`, `Up next`, `Finished`). Change them so that they compile and ask for what is there now,
  by the identifiers of part 3. You can't run them and I run them only before a version: list the ones you changed.
- The ratchets of `AppLayoutRuleTest`, `AppWeightRuleTest` and `DesignSystemRuleTest` may only go down; lower their baselines by what is gone.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh`, the whole package once, on the final code.

**Report** in `reviews/loop-library-fold-4-cleanup-swift.md`, short: files and lines gone, what stayed and why, the app tests that changed, questions, the last lines of the run.
