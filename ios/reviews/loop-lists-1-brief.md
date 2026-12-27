# Brief 1: Lists as folders in a drawer (iPhone)

For a fresh Codex session, 27 December 2026. First of three jobs: the drawer. The page of a list (brief 2) and the way between them (brief 3) come after it,
one after the other, so nobody else works in your files.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository.
Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|YabaiUITests'`; waiting for it is normal. Make no second build folder. Run only the
targets you changed, not everything. Your report must hold no paths of this Mac (the repository is public).

**Files.** You may change `FeatureLists` and its tests, `YabaiApp/ListsTab.swift` and `YabaiApp/ListsRoute.swift`. In `YabaiUI` **add new files only**. `AppCoverPile*`,
`LoopCoverField`, `LoopCoverTones`, `AppSheetBackdrop`, `LoopReadingChrome`, all of `FeatureLibrary` and the Library files of `YabaiApp` belong to another session: read, never edit.

**The specification.** Android builds the same now; `reviews/lists-android-ref/` holds a copy of its unfinished Kotlin. Port its logic and numbers one to one where this brief says
nothing else. The prototype is `../docs/design/loop-system/motion/src/lists.js` (`pile`, `listCard`) and `src/app.css` (`.folder`, `.fan`). Where they disagree, Android wins.

## 1. `YabaiUI/AppFolderDrawerPose.swift` (new)

`AppFolderDrawerMetrics` from `AppFolderDrawerPose.kt`: `reached`, `top`, `depth`, `scrolledTo`, `scale`, `dim`, `edges`, `hidden`. `nonisolated`, `Sendable`, pure, `CGFloat`. Port
`AppFolderDrawerPoseTest.kt` completely.

Add `range(scrolled:viewport:count:height:) -> Range<Int>`: the folders to draw. From the first whose depth isn't past `hidden` (never more than 6 before the front one) to the last whose own
place begins above the viewport's end, plus 2. Test: with 1,000 folders never more than `viewport / pitch + 10`; whatever is visible is in it, at every scroll offset of a sweep.

## 2. `YabaiUI/AppListFolder.swift` (new)

`AppListFolder<Cover: View>` after `AppListFolder.kt`: words (name, line, marks), `tones: LoopCoverTones?`, number of covers, size, `cover: (Int) -> Cover`. It is only the drawing plus the button;
the caller adds the menu. Every measure lives in `AppListFolderSize` / `AppListFolderDefaults` as named constants, and these two are pure functions brief 3 needs:

- `func cover(_ index: Int, width: CGFloat) -> CGRect`: a cover's place inside a folder `width` wide.
- `func name(width: CGFloat) -> CGRect` (top left and the width it may take).

Details:
- 196 high, 112 apart, corner 26, name 800 22/1.1 Manrope tracking -1.1 (20 and -1 in the tablet size: 236 high, 132 apart, cover 80), up to two lines; second line 640 13/17 with its marks, one line.
  Fan: right 18, top 20, cover 76 × 114, each further one 24 to the left and 9 lower, behind the one before, shade 0 / .14 / .28.
- The deep ground is `LoopCoverField(tones:)`. Words use `coverInk` and `coverSecondInk`. Hairline gradient (white .29 to .11), shadow as in Kotlin (its spread is -10: use an inset shape behind the folder
  as the caster; no `drawingGroup`).
- No tones means empty: `raised`, `hair`, `onBackground` and `muted`, three cover outlines, one hiding the next. It must look calm, not broken.
- High contrast: no shadow, no shade, a border in `onBackground`.
- A press lifts the covers 7 with `AppMotion.spatialFast`; nothing moves with Reduce Motion. The folder itself doesn't shrink.
- Larger text: 64 more height and pitch times (text scale - 1), at most one times. **At the accessibility sizes** (iPhone only) the fan goes under the words, the name gets all its lines, the folder is as high as its
  content and folders don't overlap: `AppListFolderSize.overlaps == false`.
- VoiceOver: one button per folder. Label = name, value = line plus "Pinned" / "Updates itself". The covers are hidden from it.
- Identifier `list-folder-<list id>` is set by the caller.

## 3. The drawer in `FeatureLists`

Port `ListsBrowse.kt`'s change (no limit of 12 on All), `ListsCells.kt`, `ListsDrawer.kt` (`drawer(columns:)`, `drawerBands`, `rowsIn`) and `ListFolders.kt` (`folderBooks`, `countLabel`, `folderLine`,
marks). Cells become `.Folder` / `.Blank`; `.Tile` and `.Strip` go, `.Letter` too if nothing else needs it. Search results, the Finished and Hidden folds and everything inside them stay rows. Kept as they are
today: the "Reading order" card first and then the places, the search field, tools and sort, `What Lists shows`, "N lists hidden", `ListsPicker`, saved place and scroll position, letter strip.
All of today's Swift tests for order, pins, hidden and finished lists must still hold; change only what asserts tiles, strips and "See all".

- Columns: `(width - 2 gutters + 20) / (300 + 20)`, 1…3, where width is what the safe area leaves. One column slides; more lie still, a place per column on All, a line of folders over the lower part of the one before.
  With several columns use the tablet size, but the phone size when the viewport is lower than 480 (an iPhone on its side). The saved cover size (`cellSizeDp`) no longer matters here.
- **One pile is one row of the `LazyVStack`**, with a fixed height `(lines - 1) * pitch + height`. Inside it only the folders of `range(...)` exist; their state changes when that range changes, not per frame
  (`onGeometryChange` that maps to the range). Each folder moves by itself in `.visualEffect`, from its own frame in a coordinate space named on the visible area; scale from the top centre; hidden past 4.6. The
  shade over it is an overlay whose opacity another `visualEffect` sets. **No `@State` may change per frame of scrolling**, and scrolling must not run a folder's `body`. Later folders lie over earlier ones, also for taps.
  With Reduce Motion: positions yes, no scale and no shade.
- Folders stop at the lower edge of the header (`safeAreaInset` in `ListsTab`), which is opaque. Nothing may show above it.
- The scroll position keeps its meaning (cell index + offset): inside a pile it is the folder's own line. Restoring, a new place going to the top, "resize keeps its row" and the letter strip work with it. A letter
  brings its first folder to the front (`scrolledTo`), and the current letter is the front folder's.
- Moving folders when pins, sort or a new list change the order: animate as today's list does, never while scrolling.
- Menu: long press gives today's `state.menu(list)` through `appContextMenu`, with the folder's shape as its preview. The visible ⋯ on tiles goes; VoiceOver must reach the same actions.
- Finished stays last of your lists and shows its newest books first; a list in Finished's folder line reads "N books · Fills itself".
- `ListPresentation` gets what a folder draws (line, marks, first three books, whether titles are counted), computed once per catalog as today, not in a `body`.

**Covers and colour.** `ListFolderArt { cover, tones }`, injected as `ListCover` is. Folder covers ask for the smallest `LibraryCoverImageVariant` that is still sharp at 80 points on a 3x screen, through
`VisibleResolvedLibraryCover`. The colour comes from `libraryCoverPalettes` with that same small image: known ones at once (`inMemory`), the others in a task that ends when the folder leaves; slate until then; a book
without a cover gets the colour of its drawn jacket (as Android's `LibraryCoverTones.kt`; look at `LoopReadingCard.light`). New file `FeatureLists/ListFolderTones.swift`. Folders outside the range load nothing.

## 4. Tests and pictures

Beside the ported ones: cells for 1, 2 and 3 columns; 200 and 1,000 lists build quickly and draw only the range; the position round trip (index and offset → y → the same); a folder's line for each kind of list, empty, one title, a series among
them, partly read; contrast of name (4.5:1) and line on the ground for all themes. Hosted Mac renders like `LoopListsOverviewRenderTests` into `.build/loop-lists-overview/`, at 393 × 730, in Graphite and Paper: few lists,
an empty list and Finished among them; 200 lists scrolled to the middle; accessibility text; 1080 × 730 with three columns. Look at them yourself and correct what is wrong.

**Report**, `reviews/loop-lists-1-swift.md`, at most 80 lines: what was built, what differs and why, the tests run with their result, what you could not check (what I must look at on the simulator), everything you
noticed outside your files.
