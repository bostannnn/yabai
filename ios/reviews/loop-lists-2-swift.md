# Lists 2 · The page of a list

- YabaiApp/ListsTab uses FeatureLists/ListsPageOverlay to fade the page over the live drawer.
  The drawer keeps its position and loses hit testing and accessibility while covered.
  The tab owns the editor destination and Filters. The page has its own Back and tools.
  ListsRoute supplies the cover visibility callback. ListsRouteState, ListsScreenState and
  ListsScroll protect the open page's scroll flag from the drawer and same-list editing.
- UserListPageLayers owns one vertical scroll view. The name and sheet crossing the bar
  each change one Boolean. The 52-point bar stays fixed and selection pins below it.
  UserListHeader and UserListPage+Views use the first jacket's deep colour through the
  shared ListFolderTones resolver. Empty pages use normal ink. Rules scroll horizontally.
- UserListFacts and UserListPageState prepare totals from the unfiltered books, using
  libraryPageCount only when every title has a known length. UserListPage shares the
  existing page calculation with Continue. ListPageMenu and UserListPageControls move
  editing and offline downloads into More. Keep shows a check, state and supporting line.
- Lists keeps three columns below 700 safe points. From 700 the grid fits at least five
  140-point covers, reducing gaps and margins together until the standard ones fit.
  ListPageJacket reserves room for badges on generated jackets. The library's visible
  wrapper lacks a placeholder slot, so these use ResolvedLibraryCover with the same
  Grid request keyed by item and generation. Badge text scales up to 1.2×. Progress can wrap.
- New YabaiUI files AppInteractiveBack and LoopListPageStyle hold the gesture and type.
  Brief 3 can reuse the package name style, inset, bar height and swipe callbacks.

## Behaviour and labels
- Compared with UserListPage.kt, UserListHeader.kt, UserListBooks.kt, FinishedBooks.kt,
  ListDownloads.kt and ListsRouteState.kt. The brief and Loop phone prototype supersede
  the old mosaic, pushed list page, inline commands and wrapping rule row. The existing
  iOS collection rows, rating lines, narrowing, missing items and dialogs remain.
- No identifier changes. Back is now “Back”. The bar repeats the list name after scrolling.
  “Sort” is the current order (“List order” for Custom). “Books · N” becomes “Books N”,
  “Titles N” or “Series N”. Resume says “Continue · page N” when known, or “Read next”
  for an unstarted book. Edit and Keep are in “More for this list” with Change filters
  where applicable. LoopJournalListsWalkthrough.testZZManualBookOrder must open More
  before Edit. The UI walks are unchanged as requested.
- Checked the editor binding, ReaderDestination, library.itemActions and book presentation,
  LibraryFilterSheet and the Add books library mode against the host wiring and Mac tests.
  Verify these round trips, tab switching, rotation, VoiceOver focus, the native menu,
  safe areas, swiping and fast scrolling on iPhone. No simulator or xcodebuild used.
- The status-bar ink still needs the app root. YabaiRoot and FeatureSettings/UnifiedReaderTheme
  own the window's preferredColorScheme and are outside this brief. Request light text only
  while the active Lists bar is over deep colour, restoring theme behaviour on sheet arrival,
  editor, reader or tab change. The new iOS-only code uses UIViewRepresentable, UIView and
  UIScreenEdgePanGestureRecognizer. The tab keeps its iOS navigation bar hidden.

## Verification
- The Android Lists module has 83 test annotations and no new page UI tests to port.
  No new Kotlin cases to port or skip. Added 11 Swift tests in
  LoopListPageTests and LoopListPageRenderTests, reusing LoopListsOverviewRenderTests.capture.
  They cover actions, facts, contrast, widths, Back, scrolled selection, drawer lifetime,
  and bounded jacket requests for 500 books. Without a VoiceOver client the Mac host
  returned no AX children. The hiding and hit-testing modifiers have a source check.
- Inspected Graphite and Paper in YabaiKit/.build/loop-lists-overview/page-*.png.
  Each has own, smart, read-only, Finished, empty, selecting, large type and landscape.
  Also checked scrolled-selection.png. Fixed the Mac menu glyph, title/badge collisions
  and cut-off progress. The initial sandboxed test discovery stalled creating a temporary
  file. Stopped that helper and reran outside the sandbox with the same lock and build.
- Ran `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|YabaiUITests|YabaiAppTests'`.
  Results in order for YabaiUI, YabaiApp and FeatureLists follow.
```text
✘ Test run with 252 tests in 44 suites failed after 2.775 seconds with 10 issues (including 9 known issues).
✔ Test run with 133 tests in 23 suites passed after 9.100 seconds.
✔ Test run with 174 tests in 33 suites passed after 13.210 seconds.
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)
```

- The only unexpected issue was the existing DesignTokensTests.sourceProvenanceMatchesIncludingUsageAndSchema
  failure identified in the brief. Left it unchanged. git diff --check passed.

## Library layers and plan

Replace UserListPageLayers alone. Retain the sheet position per open list across editor, reader and tab returns.
Measure the variable header, snap between fully revealed and tucked against the bar, and pass further scrolling
to the books. Reverse that handoff at the top. Keep selection pinned, show the compact name once the large
name clears the bar, and switch the bar and status area from deep to page ground at contact. Preserve the
scrolled signal for Back and the flight, avoid rebuilding the header per frame and omit the tint for empty lists.

IOS_PORT_PLAN can record Lists page implemented with one scroll view. Phone checks, status-bar integration,
the folder flight and the shared Library layers remain.
