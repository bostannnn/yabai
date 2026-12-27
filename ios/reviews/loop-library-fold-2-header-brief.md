# Brief 2 of 4: the books behind the list, and the bar they fold into (iPhone, slice 3 of the Library plan)

For a fresh Codex session, after [part 1](loop-library-fold-1-logic-brief.md). It writes new files: the header, its words, its touches, the bar and the
list's upper edge, in every state. No screen uses them yet; [part 3](loop-library-fold-3-page-brief.md) puts them in.

**Rules.** Those of part 1, word for word: `AGENTS.md`, only under `ios/`, no commits, no simulator, tests through the lock, only the changed targets.
Don't touch `LibraryScreen.swift`, `LibraryScreenState.swift`, `LibraryViewportTracker.swift`, `ReadingHeader.swift` or `YabaiApp`, except the gallery (section 7).

**The specification** is the Kotlin in `../feature/library/src/main/java/com/example/unifiedreader/feature/library/`: `LibraryPileLayer.kt`, `LibraryPileWords.kt`,
`LibraryPileWindow.kt`, `LibraryFoldBar.kt`, `LibraryFoldHeading` in `LibraryFoldList.kt`, `libraryFoldedCover` and `libraryFoldSheet` in `LibraryFoldState.kt`; what they
have to do is in `../app/src/androidTest/java/com/example/unifiedreader/LoopLibraryPileTest.kt`. Then `../docs/design/system/project/components/LibraryHome/README.md`, "On a phone the books
you are reading lie behind the list", and the table "What the prototype doesn't show" in `../docs/design/loop-system/motion/LIBRARY_BUILD.md`. A trial of the same thing, tried on a simulator:
`YabaiApp/LoopFoldTrialBehind.swift` and `LoopFoldTrial.swift`. One Swift file per Kotlin file in `YabaiKit/Sources/FeatureLibrary/`, the same names.

**How it looks:** Android's pictures are in `../../library-phone-157d08/output/captures/loop-library-phone/` (`now`, `states`; the prototype's own in `prototype`). Look at the ones you need; the iPhone should show the same.
Read "What the iPhone should know" in the same document for the timings.

Everything takes a `LibraryFoldPage` from part 1. All heights count from the lower edge of the status bar; the colour goes on under it.

## 1. What a scroll may cost

The list's position changes on every frame. So:

- The position is read in small `ViewModifier`s whose content is already built (`Behind` in the trial shows how), never in the body of the layer, the window or the bar.
  They change only offset, scale and opacity. Nothing is laid out, no cover, text or field is built anew.
- The same holds for a swipe: `pile.position`, `lean` and `distance` only in such modifiers; `front`, `settled` and `isMoving` anywhere.
- Test both: host the layer and the bar in a window on the Mac, as `AppCoverPileWindowTest` does, move the fold and then the pile in thirty steps, and count how often the
  body of a cover, of a title and of the layer ran. During a fold: not once, apart from the one change of `isUp`.

## 2. `LibraryPileLayer.swift`: behind the list

It takes no touches and is hidden from VoiceOver.

- `LoopCoverField` over the whole window, also under the status bar. It isn't cut off at the list's edge as on Android: the list has a ground of its own, and a field that doesn't change
  its size isn't drawn again.
- The tones come from the app's cover colours (`LibraryCoverPalettes`, as `LoopReadingCard` reads them): slate until a cover is read, then its own; the drawn jacket's ink only for a book
  without a cover. A failed lookup isn't tried again on every frame, and `libraryCoverGeneration` starts it anew.
- `AppCoverPile` with `VisibleResolvedLibraryCover`, the large grid size, no read badge. Its place is `metrics.coverAt(pose)`; `gathered` is twice the pose. Pressed, it gets
  smaller by `AppMotion.pressedScale`. The front cover is the source of the book page's opening (`LoopSheetSource`, `bookOrigin`, as in `LoopReadingCard`). With a
  keyboard on it, it has a ring of 3 in the ink.
- The shade that the list throws: 44 above its edge to 28 below it, black from 22 % to 40 %.
- **Pulled down** (`fold.pulled`), covers and words go down with the list by the same way. The bar stays.
- **While held** (results, picking, adding to a list) covers and words fade out with `AppMotion.effects`; the colour stays.
- **Loading:** three quiet shapes and quiet words in the ink at 14 % and 8 %. **Nothing in progress:** "Nothing in progress" and "Open anything below to start", no cover.

## 3. `LibraryPileWords.swift`

- The words of the front book and of its neighbours lie in one place and go with their covers, 130 a book, gone at just over half a book (`sweptWith`). While the list comes up they are gone at
  34 % and rise by 42 % of the way.
- Title 27, extra bold, one line that shrinks to 20, then two lines (`AppAutoSizedText`, or its layout: no text may be measured on a frame of a scroll). `lineLimit` 2 is the end; VoiceOver has the whole title.
  Then the line, the progress (250 × 5; a part for each issue with gaps of 2) and the facts, side by side or, `stacked`, below each other. Weights that Manrope has, as `AppWeightRuleTest` demands.
- White ink from `coverInk` and `coverSecondInk`, never black or an opacity of the text colour of the theme. In High Contrast these are the theme's.
- Sizes follow Dynamic Type up to `.accessibility2`, as the metrics do: `.dynamicTypeSize(...DynamicTypeSize.accessibility2)` on layer, window and bar.
- The ⋯ stands at the end of the title's line, drawn here, touched in the window.

## 4. `LibraryPileWindow.swift`: the first row of the list

A transparent row as high as the way the list travels, less the stack's own spacing. It has the touches and is what VoiceOver and a keyboard find.

- `appCoverPileSwipe` over all of it. Vertical drags stay with the page.
- **The front cover and the words** read the book: a `Button` with a style that only reports `isPressed`, so the system ends the touch when the page scrolls or the pile turns. A swipe, however
  quick, is never a tap (Android had to fix this: `aPullOrASwipeOnTheFrontBookIsNeverATap`). **A cover beside it** comes to the front: a tap with its place, through `metrics.booksAside`.
- **A long press on the front cover** opens the menu a cover in the grid has (`libraryItemMenuEntries`, `.contextMenu` with the cover as its preview), not the details as on Android.
- **The ⋯** is a button of its own, `AppLayout.iconTouchSize` in both directions, "Details".
- **VoiceOver:** one adjustable element, label "In progress", value from `appCoverPileAccessibility` with the words' `spoken`, a default action named "Continue", "Read" or the reading order's word, and an
  action "Details". One book is not adjustable. While loading: "Loading the books you are reading". Without any: "Nothing in progress. Open anything below to start".
- **Keyboard:** focusable; left and right turn the pile (from right to left they change places), Return reads. Nothing else is swallowed.
- While held the row takes no touches and VoiceOver doesn't find it.
- A small `UIViewRepresentable` in this row finds the list's `UIScrollView` and gives its refresh wheel the ink's colour. It sets nothing else, and nothing breaks if it finds none.

## 5. `LibraryFoldBar.swift`: the bar

59 high, always there, without a ground of its own. Part 3 puts the library's name and the tools on it.

- The title beside the small cover, 15.5 and one line, with a progress line of 3 below it, at most 150 wide. They come from 62 % to 96 % of the way and rise by 16 from 55 % on. Neighbours sweep by 40.
- They leave the tools their room: two touch targets and the inset. Search isn't in the bar on iPhone, it is the tab bar's.
- With the list up, not held, everything left of the tools is one button, "Continue: Glass Meridian, J. R. Okafor, 33%, …", that reads. Before that the element isn't there.
- `libraryFoldName(fold)`: a modifier for the library's name, gone from 20 % to 50 % of the way, out of VoiceOver and of reach once the list is up.
- `LibraryInProgressButton`: `AppIcons.PileN`, 20, and the number, 15, in a capsule 40 high with the touch height of the other tools, on the glass of the other tools (`LoopReadingControl` over art); filled in the ink while the list
  shows only those books. Label "In progress", value the number, the selected trait when on. It goes with the name.

## 6. `LibraryFoldHeading.swift`: the list's upper edge

- A container for the heading's row: ground over the whole width (the row lies inside the gutters), round upper corners of 28 (`radiusSheet`), a hairline along them, a grabber of 36 × 4 seven
  below the edge, and a soft edge of 10 below it under which the covers slip away. The buttons are higher to the touch than they look, so the row is 10 lower than its content.
- `libraryFoldGround(range:)`: the ground of the whole list as **one still background** of the stack, from the heading's middle to a window's height below the last row, so that no bounce shows the colour behind it.
  It is a plain rectangle and moves with the content; nothing reads the position for it.

## 7. Pictures

Extend `YabaiApp/LoopPileGallery.swift` by the scene `library`: these views, really scrolling, with a stack of plain rows below. `-YabaiFoldState` is one of `open`, `half`, `up`, `held`, `two`, `one`, `none`, `loading`,
`unread`, `issues` (12 of them), `manyIssues` (30), `order`, `longTitle`, `pulled` (60 down). `-YabaiPileTheme` as before. The books and pictures are the gallery's own; give the layer its covers through the
same closure the app uses, or as an argument with that default. Half, up and pulled are set, not scrolled to.
I take the pictures, on an iPhone and an iPad, also with large text.

Render tests on the Mac for every state in Graphite, Paper and High Contrast: which text is there, that nothing is cut off at `.accessibility2` on 320 and 393 points, that the small cover ends at 20 from the start and 34 wide,
and that from right to left it ends on the right.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|YabaiAppTests'`, once, on the final code. iOS-only code can't be compiled here: read it twice.

**Report** in `reviews/loop-library-fold-2-header-swift.md`, short, as in part 1, with what only a simulator can show.
