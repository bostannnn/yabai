# iPhone review of Search, Filters, Sort and sheets

Reviewed `git diff d6493b79 -- .` against the three briefs, the Android changes in `93b07d8a..3cb10d36` and the current source. Findings are from code inspection. I ran no builds or tests. Timing, focus and on-device rendering are unverified. Swift source paths start at `YabaiKit/Sources/`. Test paths start at `YabaiKit/Tests/`.

## Findings

### 1. **should fix** — Neither Length handle moves with VoiceOver or arrow keys

`FeatureLibrary/LibraryPagesFilterSection+Views.swift:24–26`, `YabaiUI/AppRangeSlider.swift:16–25,59–74`, `YabaiUI/AppControls.swift:58–81`, `FeatureLibrary/LibraryPageRangeModel.swift:27–50`.

Open Filters → Length with no range. Increment the lower handle repeatedly or decrement the upper one. Both stay put. The caller leaves `steps` at zero, so each action moves 1% of the 0–15 track. The model rounds 0.15 to 0 and 14.85 to 15 before the next action. With 100 pages entered, the lower handle exposes “7”, its index in `CoreModel/LibraryPageFilter.swift:43–45`.

Brief 1 requires working keyboard and VoiceOver steps. Advance to the next or previous stop and format the accessible value in pages, including open ends. Test the actual adjustment path in both directions.

### 2. **should fix** — A docked panel ignores a second tap on the same chip

`FeatureLibrary/LibraryFilterRow.swift:15–18,101–102,114–116`, `LibraryScreenState.swift:494–498`, `LibraryFilterSheetHost.swift:26–30`, `LibraryFilterSheet.swift:166–170`.

At 840 pt or wider with normal text, apply an author. Tap that author's chip in the grid, tap Done, then tap the same chip again. The overview stays open. Done pops the local page but the screen still holds “Author”. Writing the same name again triggers neither change handler. Tapping the active Filters button also sets open to true again, so it cannot hide the dock.

`LibraryScreen.kt:788–795` toggles the dock and `LibraryFilterSheet.kt:113–116,233–236` consumes a new request on every chip tap. Wire the live screen to those two actions. `FeatureLibraryTests/LibraryScreens2AddedTests.swift:215–225` exercises a separate `LibraryFilterDockState` that the screen never uses.

### 3. **should fix** — Changing window width discards the open filter page and draft

`FeatureLibrary/LibraryScreen.swift:54–55,76–80,96–97`, `YabaiApp/LibraryRoute.swift:265–274`, `FeatureLibrary/LibraryFilterSheetHost.swift:10–21`, `LibraryFilterSheet+Views.swift:59–69,139–146`.

Open Filters from the main button in a wide window, open Author, type a name, then narrow the window below 840 pt. The sheet starts at the overview without the query. The dock and sheet have different host instances. Each builds a new owner from the grid's last requested panel. Internal navigation and the query live only in the outgoing owner. The edited smart-list name also lives in the outgoing surface, so crossing the threshold while renaming loses that draft.

Brief 2 requires preserving the panel's place. Kotlin keeps page and query in saved state (`LibraryFilterSheet.kt:230–238`). Keep one editing session above the layout switch, including the draft name. The state loss follows from the two initializers. Native dismissal ordering during the switch remains unverified.

### 4. **should fix** — Search offers a filter that silently does nothing

`CoreModel/LibrarySearchMatches.swift:80–122`, `FeatureLibrary/LibrarySearchPanel+Views.swift:66–74`, `LibrarySearchPanelState.swift:175–185`, `YabaiApp/LibrarySearchPanelHost.swift:73–78`.

Hide Genre in Settings → Filter chips, leaving another section enabled. With no filters applied, search for a genre such as Adventure and tap its “Filter by” row. Search closes, the query clears and All books has no new chip. Suggestions consider every genre. The outcome handler applies only panels in the visible list. A shelf suggestion also has no possible destination (`CoreModel/LibraryFilters.swift:182–195`).

The LibraryFilters design says a suggestion applies its value and shows its chip. Android shares the guard in `app/LibrarySearchPanelHost.kt:138–143`. Exclude unavailable destinations before taking the first three suggestions, or support applying hidden filters consistently. Recheck eligibility on tap before closing.

### 5. **should fix** — A catalogue refresh leaves the previous tag actionable

`FeatureLibrary/LibrarySearchPanelState.swift:74–81,93–100,121–130,146–162`, `LibrarySearchPanel+Views.swift:19–21,66–74`, `YabaiApp/LibrarySearchPanelHost.swift:129–164`.

Search for “Japan” and wait for its tag. Keep the phrase unchanged while a sync removes that tag. Tap the old row before the replacement suggestions finish. The old filter can be applied to the new library. The update invalidates covers and increments the revision, but leaves suggestions intact and marks the same query current. The revision check protects “No matches” only. A row tap checks just the phrase and readiness.

The stale state and accepted action follow from the code. The tap window was not measured. Invalidate suggestions when their pool or sorting changes and check the displayed suggestion revision at selection. Extend `FeatureLibraryTests/LibrarySearchRenderTests.swift:27–42` to replace the pool with one lacking Japan and try the stale tap. It currently checks only the replacement cover index after the update.

### 6. **should fix** — Series can say “All 1 read” for an unread book

`YabaiApp/LibraryScreenBinding.swift:68–75`, `CoreModel/LibraryFilters.swift:347–366,397`, `FeatureLibrary/LibraryFilterCovers.swift:92–95`, `LibraryFilterSections+Views.swift:26–29`, `LibraryFilterOverviewSections.swift:3–8`.

Use a series with a finished PDF and an unread EPUB. Pick EPUB, open Series and wait for the covers. The total is one because the facet respects Format. The read count is also one because it scans the entire source series, including the excluded PDF. The formatter takes the “All” branch. Picking this series returns only the unread EPUB.

The LibraryFilters rule says counts reflect the other filters. Kotlin shares this mismatch in `LibraryFilterFacetPage.kt:151–153` and `LibraryFilterCovers.kt:45–47`. Compute completed and total counts from the same contextual series membership. Keep the full index for jackets.

### 7. **should fix** — Different capitalization can turn a two-book genre into one result

`CoreModel/ItemMetadata.swift:118–129,146–147`, `LibraryFilterFacetCounts.swift:80–94`, `LibraryFilters.swift:201–203,239–247`, `FeatureLibrary/LibraryFilterSectionsModel.swift:121–135`.

Use two books with the genres “Fantasy” and “fantasy”. Open Filters and tap the single Fantasy choice showing 2. Only one book matches. Metadata keeps each book's spelling. The facet tallies by lowercase key, but the toggle stores only the first spelling and the predicate uses literal membership. If another filter changes which spelling comes first, the selected row can also disappear from Selected (`LibraryFilterSheetModel.swift:198–209`).

The displayed count must describe what the pick returns. Keep the literal source values behind each displayed choice and toggle the group together, as the sheet already does for language codes. This is a shared model issue exposed by the new rows.

### 8. **should fix** — Length can show no picks while still excluding books

`FeatureLibrary/LibraryFilterOverviewModel.swift:143–161`, `LibraryFilterOverviewPresentation.swift:12–19`, `LibraryAppliedFilters.swift:55–62`, `CoreModel/LibraryPageFilter.swift:32–36`, `LibraryFilters.swift:115–118`.

Use books under 150 pages, over 500 pages and one with no page count. Tap Short, then Very long. Both highlights disappear. Done leaves an “Any pages” chip and the unknown book is still missing. The run spans every bucket, producing a nonempty filter with two nil bounds and `includeUnknown == false`. Reading the range back maps those bounds to an empty selection.

`LibraryFilterOverviewModel.kt:141–165` has the same ambiguity. Preserve all four highlights and label this case “Known lengths” if it excludes unknowns. Clear the filter when every book is included.

### 9. **should fix** — Cancelling a slider drag leaves an unapplied number on screen

`YabaiUI/AppHorizontalScrub.swift:128–143`, `AppRangeSlider.swift:44–55`, `FeatureLibrary/LibraryPagesFilterSection.swift:17–42`, `LibraryFilterSheet.swift:161–170`.

Start with no range, move the minimum to 100 and interrupt the drag before lifting, for example by backgrounding the app. Return, tap Done and reopen Length in the same sheet. On the recognizer's cancellation path the handle and text still show 100, but the books and chips have no minimum. Cancellation clears only `activeUpper`. The longer-lived page state keeps `dragPositions` until the committed range changes. Done only finishes focused fields.

Brief 2 commits on release. Add a cancellation callback that discards the preview and restores the committed bounds. The state after cancellation is deterministic. Delivery of that event during backgrounding needs an iPhone check.

### 10. **should fix** — Turning on Reduce Motion or Increase Contrast leaves the page moving

`YabaiUI/AppSheetBackdrop.swift:30–46,55–72,89–104`, `AppSheetSurface.swift:152–154,271–277`, `AppSheetUnderlays.swift:178–190`.

Open Sort normally, enable Reduce Motion with the sheet still open, pull partway, release and close. The page remains scaled and follows and springs back even though the foreground now uses reduced motion. Increase Contrast also leaves the existing page transform in place. The environment updates only `allowsMovement`. The active step and fade mode are captured once per owner.

Brief 1 requires a still page and a 160 ms fade under Reduce Motion. `SheetStepBack.kt:40–49` checks contrast on the current render. On a new restriction, stop the transform animations, restore identity for the root and covered sheet, retain the shade depth and update the fade policy. Keep a page that started still at rest until dismissal.

### 11. **should fix** — Rotation can leave the entrance spring on the old axis

`YabaiUI/AppSheetStage.swift:29–37,62–74,111–116`, `AppSheetSurface.swift:141–147,240`, `AppSheetBackdrop.swift:49–53`.

Start opening Sort from the bottom and rotate to landscape during arrival. The panel lays out at the side while the presentation layer still has its original vertical translation. The side-change handler retargets the backdrop only. The stage installs one animation from the initial dimensions, and the probe's `started` flag prevents another arrival. A same-edge resize also leaves the old travel distance.

Brief 1 requires motion from the panel's current edge. On a geometry change during entry, settle the presentation or retarget from its current layer position using the new geometry. The missing retarget is visible in code. The size of any visible jump is unverified.

### 12. **should fix** — Opening Filters and scrolling tags repeat library-wide work on the main actor

`YabaiApp/UnifiedReaderScaffold.swift:157–168,284`, `AppCore/AppLibraryTags.swift:38–47`, `FeatureLibrary/LibraryFilterSheet+Views.swift:103–109`, `LibraryFilterSheet.swift:76–119`, `CoreModel/LibraryTagSorting.swift:112–143`.

Open Length in a 10,000-book library, change a pick, then scroll through About. Each fresh sorting context triggers a synchronous source filter, metadata extraction, counting, guessing and sorting, even on Length. The scaffold constructs a new context on each evaluation. Each eligible visible row then filters that inventory again and repeatedly normalizes names just to decide whether to offer a long press.

The work is synchronous in the main-actor sheet owner. I did not measure a stall. Build the tag inventory off the main actor by catalogue and sorting revision, and precompute direct and grouped long-press targets. Preserve the existing location precedence and ambiguous-group check.

### 13. **should fix** — Find and the letter rail repeatedly scan large lists

`FeatureLibrary/LibraryFilterFacetPage+Views.swift:50–57,114–145`, `LibraryFilterSheetModel.swift:185–235`, `LibraryFilterComponents.swift:3–16`, `LibraryFilterSectionsModel.swift:138–162`.

Open Author with thousands of names, type several letters, clear the field and scroll near Z. Each query rebuilds and sorts the entire set before filtering it. The view then counts distinct values again and builds all row IDs. Each change of the first visible row searches from the start of the row array for the active letter. Overview Find separately builds and sorts all matches per panel before taking eight.

These are synchronous view computations. Kotlin derives the active letter from the much smaller set of section starts (`LibraryFilterFacetPage.kt:169–174`). Cache sorted display keys and counts, compute query matches off the main actor with cancellation, and map row IDs directly to letters. Scroll latency was not measured.

### 14. **should fix** — VoiceOver gets no on/off value for “Include unknown length”

`FeatureLibrary/LibraryPagesFilterSection+Views.swift:33–38`, `YabaiUI/AppControls.swift:43–53`, `AppSettingsList.swift:108–116,165–175`.

Open Length with some unknown counts, pick a range and toggle the row. The visible switch changes, but the accessible text still only describes how many books lack a count. Passing a nil change handler hides the switch from accessibility. The custom trailing view without a button label puts the row on the gesture path with no checked value.

Expose one enabled or disabled accessible toggle with the current value and the unknown count. The Fade read books row in `LibraryBrowseControls+Views.swift:103–107` already supplies a single label and value. Actual VoiceOver speech was not tested.

### 15. **should fix** — The alphabet rail does not fit a short window or provide a 44 pt target

`FeatureLibrary/LibraryFilterFacetPage+Views.swift:133–148`, `LibraryNavigationControls+Views.swift:16–19`, `YabaiUI/AppLetterStrip.swift:4–7,35–52,59–68`, `AppSheetSurface.swift:210`.

Open a section covering A through Z in a 375 pt tall landscape window. The strip alone needs 390 pt before padding, the header, Find and Done. It sits outside the scrolling list inside a clipped panel. The drag area is only 18 pt wide. Mixed alphabets make the overflow larger.

Briefs 1 and 2 require reachable controls and a usable rail. Give the strip a 44 pt hit area and fit its visible marks and drag mapping to the available height. The size conflict is arithmetic. Which end clips depends on layout.

### 16. **small** — Zero-count rows behave differently in Find and long sections

`FeatureLibrary/LibraryFilterSheetValues.swift:14–36`, `LibraryFilterSections+Views.swift:33–41,57–60`, `YabaiUI/AppCheckRow.swift:94–97`.

Open Filters with an English PDF and a French EPUB. Pick PDF and search the overview for French without closing the sheet. The retained French choice now has zero books. Swift disables it. Android's Find and long list omit the enabled argument, which defaults to true (`LibraryFilterSections.kt:94–109`, `LibraryFilterFacetPage.kt:146–162`, `AppCheckRow.kt:46`).

The LibraryFilters design explicitly disables empty choices, so this is a specification conflict. For strict Kotlin parity, remove the extra gate on these two row paths. If the design wins, keep the gate and record the exception for both platforms.

### 17. **small** — The Filters accessibility renders use normal-size Loop text

`FeatureLibraryTests/LibraryFilterRenderTests.swift:60–80,96–104`, `YabaiUI/UnifiedReaderThemeTokens.swift:30–57`, `YabaiUI/LoopBookControls.swift:28–52`.

Compare the Large and Accessibility 3 cases for Length or Sort. The layout branches change, but the Mac text scale stays at its default of 1. Both text modifiers read `phonePreviewScale` on macOS. The test only changes `dynamicTypeSize`, and the bitmap checks cannot catch the missing scaling.

Brief 2 requires actual accessibility-size renders. Set the preview scale as in `FeatureLibraryTests/LibrarySearchRenderTests.swift:124` and verify a measured text or row height grows.

### 18. **should fix** — Cancelled Search work can still scan and retain the whole catalogue

`FeatureLibrary/LibrarySearchPanel+Views.swift:19–21`, `LibrarySearchPanelState.swift:113–156`, `CoreModel/LibrarySearchMatches.swift:90–122`, `FeatureLibrary/LibraryFilterCovers.swift:11–34,76–85`.

With 10,000 books, type several two-or-more-letter prefixes quickly and close Search during the first index build. Each edit and each delivered results update increments the task revision. Once a suggestion scan starts it visits six categories per book and sorts the matches before observing cancellation. Older jobs can compete with the current query. A private fallback index also finishes building and writes to its owner after cancellation, even when no screen will reuse it. This is finite work. I did not measure latency or a leak.

Brief 3 requires typing to stay responsive and the project requires cooperation with cancellation. Key suggestions by phrase, pool revision and sorting. Check cancellation in batches. Let the library own reusable builds and cancel abandoned private builds. The existing ticket check correctly stops late suggestion publication.

### 19. **should fix** — A late dismissal can close a reopened sheet on the same presenter

`YabaiUI/AppSheet.swift:39–42,61–84,151–164`, `FeatureLibrary/LibraryBrowseControls+Views.swift:20–38`, `YabaiUITests/AppSheetMotionTests.swift:58–74`.

**Unproved on device.** Close Sort, then immediately reopen it from the same button. If the first native dismissal callback arrives after the new open request, it hides the backdrop, clears `showing` and writes false to the new request. The UUID belongs to the modifier lifetime. The replacement test uses two distinct UUIDs and never runs this callback. Whether UIKit allows that ordering on a rapid tap is unverified.

Brief 1 requires late callbacks to leave a replacement alone. Serialize remounting behind the previous dismissal or bind each callback to its own presentation generation. Test close → reopen → old callback through the presenter.

## Checked and found right

- Hidden applied values are appended to the chip model. The grid excludes the dimension represented by its heading. “In progress” uses the same reading-status selection for the heading and filters.
- The default overview order, custom order, language-code grouping, number-field commit on Done, and preservation of other picks on page Clear follow the models. The overview retains its section ID on ordinary Back.
- Tag long press and tap are exclusive. Eligible rows also expose “Sort tag” as an accessibility action. Sort reversal, locked choices and the five cover-size stops reach the existing callbacks.
- The cover index builds off the main actor, caps ordinary groups at three and orders complete series by year and title. Equal pools can reuse the screen index. Visible book and jacket views request covers. I found no evidence of duplicate network transfers from those callbacks.
- Search caps recent books at six, suggestions at three and visible results at 50. Show all uses the full count. Changing the phrase invalidates old taps. The field and footer use safe-area insets and list dragging requests keyboard dismissal. Clear search has an explicit label and a 48 pt content shape.
- Disabled check rows and facet buttons use the specified 38% opacity. High Contrast uses white text on a flat raised surface and removes sheet shadows. The same dimming still applies in High Contrast.
- Close, shade and successful drags converge on the presentation binding. The filter owner guards repeat dismissal. A cancelled sheet pan restores scrolling and settles the panel. Distinct backdrop owners reject late hides. The book keeps its separate zoom and 22% shade, and its own underlay stays still.
- The stage host and underlay references are weak. Exit snapshots ignore touches and accessibility and are removed by transaction completion. I found no new display link, notification observer or direct controller retention cycle. Modal traits and Escape are present. Actual focus containment and return, uninterrupted touch delivery, teardown on owner removal and backgrounding, and final contrast on glass remain unverified.
- No added SF Symbols, feature-level literal dimensions, new dependency or generated-token edits found. The old tile, cover-stack and letter-grid controls are gone.
