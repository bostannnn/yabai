# Brief 3: a folder becomes its page (iPhone)

For a fresh Codex session, 27 December 2026. Last of three jobs; read `reviews/loop-lists-1-swift.md` and `-2-swift.md` first.

**Rules and files** are those of `reviews/loop-lists-1-brief.md`: read its first two paragraphs. Filter for tests: `FeatureListsTests|YabaiAppTests`.

**The specification**: `ListFlight.kt`, `ListFlightPose.kt`, `ListFlightStage.kt` in `reviews/lists-android-ref/` (all numbers and ramps, one to one), and the prototype's `fromFolder`, `ListPage.ready/going/paint` in `../docs/design/loop-system/motion/src/lists.js`.

## What it does

The folder you touch comes out of the drawer and becomes the page: the window grows from the folder's place to the whole screen, its first covers fly in an arc to their places in the grid, 5 % after one another, its name grows into the page's name, the sheet with the books rises, everything else on the
page comes in from 55 % to 95 %. Back is the same way, 125 stiff instead of 78, both critically damped, also from the middle of a swipe from the edge, which moves it with the finger and goes on with the finger's speed, forwards or back.

- `FeatureLists/ListFlightPose.swift`: pure functions, `Sendable`, tested against numbers computed from the Kotlin formulas.
- `FeatureLists/ListFlight.swift`: `@MainActor @Observable` state: shown list, flying or not, the plan (folder, covers, name; nil means a plain fade), nothing that changes per frame except `progress`, which **only** the stage's animatable parts read.
- `FeatureLists/ListFlightStage.swift`: drawer below, page above in its growing window, flying covers and name on top. One `Animatable` view or modifier per moving part, driven by one `progress`; springs as `Animation` with an initial velocity. No timers, no display link, no `Task.sleep`. Page and drawer must not run
  their `body` per frame. Interrupting (Back while it opens, touching the folder again while it closes, a second list) goes on from where it stands.
- **Where from**: the folder's rectangle comes from its place in the drawer and `AppFolderDrawerMetrics` (offset, scale), the covers and name from `AppListFolderSize.cover(_:width:)` and `name(width:)`, scaled with it. Nothing writes state while scrolling; read a non-observed register at the moment of the tap.
  Same going back: where the folder is *then*, as pins or a new order may have moved it.
- **Where to**: the page's name and its first covers, measured once it is laid out (`onGeometryChange` into a non-observed register). A cover that has no place on the screen (hidden by filters, scrolled away, below the edge) doesn't fly; it leaves with the folder.
- Plain fade instead when the page has scrolled, less than 30 % of the folder shows, the list was opened from elsewhere (search result, a new list, a link, restored scene), or it has no folder. Restoring a scene or coming back to the tab doesn't fly.
- Reduce Motion: it simply changes, the edge swipe closes at the end.
- While flying the folder in the drawer and the page's covers and name are invisible, not removed, and no frame shows them twice or not at all. The flying covers are drawn at their larger size, from the image already loaded. Taps are ignored in the page while it opens; Back always works.
- VoiceOver goes to the page's name when it has opened and to the folder when it has closed; the flying parts are hidden from it.
- The status bar, tab bar and the drawer's header: the window grows over the header (it belongs to the drawer), the tab bar stays as brief 2 left it.
- An empty folder flies without covers; its page has the plain ground.

## Tests

Pose numbers; the plan from a given drawer and page (few lists, covered, half scrolled out, empty, two covers); landing leaves no state behind (page, folder and covers visible, `isFlying` false) after open, back, swipe back cancelled, swipe back committed, interrupted both ways, list deleted while its page is open; Reduce Motion.
Hosted renders of the stage at progress 0, .15, .35, .6, .85 and 1 in Graphite into `.build/loop-lists-overview/`; give the stage an internal way to stand still at a progress for that. Look at them beside the prototype's formula: no cover may hang out below the window, the name may not cross a cover's face for long, nothing jumps between 0 and .01 or .99 and 1.

**Report**: `reviews/loop-lists-3-swift.md`, as brief 1 asks.

## From Android's finished version

`reviews/lists-android-ref/` was refreshed: it is Android's committed code now, and wins over the numbers above. Also from there, in this job:

1. **An opened list keeps its place in the drawer until Lists is left** (`ListsRecency.kt`, its use in `ListsRoute.kt`, `ListsBrowse.kt`, `UserListBooks.kt`, the cases in `ListsDrawerTest.kt`). Without it the folder jumps to the front of "opened last" while its
   page is open, and Back flies elsewhere. Leaving = another tab; opening a book or an editor from the page is not leaving.
2. **Corners while opening** stay the prototype's on the iPhone: 26 to 46 with `unit(progress * 2)`, because its screen is round (`ListPage.paint`). Android goes to square; that is the only number not to take from it.
3. A whole swipe back brings the page 60 % of the way (`swipeBackShare`), the rest follows when the finger lets go.
4. **The reading order under way is one slim row** (`ListsCellContent.kt` / the row it uses), not the large card; it stays first. The page behind it shows the rest.
5. The page's grid takes the Library's cover size as Android's does (two or three in a row on a phone, as the reader set it), through the columns function `ListsScreen` used before.
6. The empty folder has the same shadow as the others (it does already; keep it).
7. Rename `AppFolderDrawerPose.swift` and its test to `AppFolderDrawerMetrics`.

## Since brief 2

- Its code stands as you find it, committed. `ListsPageOverlay` is what your stage replaces; keep its promise that the drawer lives on under the page.
- The clock over the deep colour: the Library's branch has a small `LibraryStatusBar` for that, used once it is merged. Don't build one; don't touch `YabaiRoot`.
- `YabaiUITests` were updated by hand for Edit inside More. Name any label or identifier you change.
