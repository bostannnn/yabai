# iPhone Journal review

**Request changes.** Fix the save ordering first. An earlier save can replace a newer rating and draft while the reader is still editing. The new restore test also misses a draft restored into the wrong book.

I compared the scoped diff against HEAD, read all 13 untracked files and traced the Compact paths against the working Kotlin sources, Journal rules, brief and coder’s report. All findings are **read only**. The two calculations below use the source constants. I ran no app, build, package or scratch test.

Swift filenames refer to `YabaiKit/Sources/FeatureJournal`, except `AppJournal*` and `LoopLight` in `YabaiUI`. Tests use the corresponding directories under `YabaiKit/Tests`. Kotlin filenames refer to the Journal module’s main or test source set, except `LoopLight` in `core/ui-theme`. “Existing” marks behavior already present at HEAD.

## Findings

### 1. High · An older save can overwrite the latest edits (existing)

`JournalItemPage.swift:76–90`, `JournalReviewState+Views.swift:28–38`, `JournalScreenOwnersAddedTest.swift:213–225` · `JournalReviewState.kt:23–40`, `JournalSheet.kt:351–362,398–401`

Start unrated. Type “A”, tap 3 stars, type “AB”, tap 5 stars, then deliver the first save’s snapshot. Kotlin keeps 5 stars and “AB” because both fields were edited. Swift compares the last submission with the **current draft**. They match, so it replaces both fields with the incoming 3 stars and “A”. The existing test even expects a conflicting snapshot to win. Track edits independently and only acknowledge the matching submission. Test two outstanding saves, including a cleared rating, through the item page owner.

### 2. High · The new restore test accepts a draft for the wrong book

`JournalReviewStateTest.swift:31–41`, `JournalReviewState+Views.swift:4–15,24–26` · `JournalReviewStateTest.kt:39–52`, `JournalReviewState.kt:44–59`

Save book one’s cleared rating and “Draft”. Restore that payload directly into book two, whose values are 5 and “Other”. Kotlin rejects the foreign draft. Swift’s saved value has no item ID, so the initializer accepts nil and “Draft”. The new test restores into one and then calls `update` for two, testing a different operation. Bind saved edits to the item ID, preserve which fields were edited, and restore the same payload into two fresh owners. This is a demonstrated owner API failure. The live item page does not itself pass a saved payload.

### 3. Medium · Calendar buttons fall below 44 pt

`AppJournalCalendarCell.swift:3–5,21–33,96–98`, `AppJournalLight.swift:21–23`, `JournalScreen.swift:100–102` · `JournalStatsCalendars.kt:80–94,219–223,382`

Kotlin uses square Compact days. Swift copies that geometry directly into a plain button. With 16 pt gutters, 20 pt panel insets and six 5 pt gaps, a 393 pt phone gives each active day `(393 − 32 − 40 − 30) / 7 = 41.6` pt. At 375 pt it is 39 pt. There is no separate hit area. Allocate 44 pt tap slots, keeping the smaller painted squares inside them. Reclaim horizontal inset or gap space on narrow phones so adjacent targets do not overlap.

### 4. Medium · The book page lacks the Done action (existing)

`JournalScreen.swift:32–36`, `JournalSheet.swift:20–26`, `JournalItemPage.swift:42–61` · `JournalSheet.kt:169–196`

Open Finished → a book and edit the review. Kotlin keeps Done available below the scrolling page to dismiss the whole sheet. Swift supplies Back for the nested page and ends the book content with Remove from journal. The reader has to use the sheet dismissal controls instead. Add a persistent Done action for item pages that closes the stack and runs the normal save path. Keep Back as a one-page pop.

### 5. Medium · VoiceOver cannot identify the peak while adjusting the hour

`JournalAurora.swift:40–44,77–98`, `AppJournalBarChart.swift:27–32` · `JournalTimePanel.kt:90–108`, `JournalHourlyPlot.kt:77–80`

For reading spread across the day with a peak at 11, Kotlin exposes “Peak · 11:00–12:00” and its duration together. Swift hides that row and the adjustable chart speaks “Spread across the day”, the range and duration. Returning to 11 gives no peak cue. Keep one adjustable element and include “Peak” in its value exactly when the selected key equals the peak key. Check adjustment away and back.

### 6. Medium · Stacks can announce a different title from the book they open (existing)

`JournalExplore.swift:61–65`, `JournalStateComputer.swift:54–56`, `JournalStateComputerTest.swift:436–449` · `JournalExplore.kt:99–105`

Use the catalog fixture with raw title “Chapter v24” and display title “Chainsaw Man”. Kotlin labels the cover with the series name. Swift passes “Chapter v24” to the cover button, so volumes from different series can sound identical. Use `displayTitle` consistently and include the volume subtitle when needed to distinguish covers.

### 7. Medium · A finished list can show stale figures (existing)

`JournalFinishedLists+Views.swift:9–10,18–19,31–39` · `JournalFinishedLists.kt:65–69`

Open list A, then refresh its book count from 8 to 9, or remove its journal record while list B remains. Kotlin resolves the selected ID against the current lists and updates or closes the dialog. Swift stores the entire old list in state, so the sheet still shows 8 and can outlive the record. Store only the ID, resolve it against the current period and clear selection when absent.

### 8. Medium · Long title sheets build every book row up front (existing)

`JournalTitleBrowser.swift:37–53`, `JournalSheet.swift:56–63,121–129`, `JournalCoverArt+Views.swift:19–21` · `JournalSheet.kt:102–109,233–243`, `JournalTitleBrowser.kt:67–72`

Open a year with 300 rated books. Kotlin supplies keyed lazy items. Swift puts all 300 rows and cover views in a regular stack, including the formatting of every browser line. The same issue affects Finished and a name’s books. This adds work before the first screen appears. Use lazy vertical stacks with stable item IDs as in What you read. The cover resolver is outside scope, so this establishes eager view construction only. It does not establish 300 network requests.

### 9. Medium · All categories repeats the maximum scan for every name (existing)

`JournalSheet.swift:35–47` · `JournalSheet.kt:247–259`

With 500 tags, Kotlin finds the maximum once. Swift builds a fresh array of 500 counts and scans it inside each of 500 eager rows. That is 250,000 count visits just to scale the bars, delaying the sheet. Compute the maximum before the loop and pass it to each lazy row.

### 10. Medium · A full Year draw repeats the streak and title calculations

`JournalStatsContent.swift:66–89`, `JournalScreen.swift:138–142`, `JournalStatsCalendars+Views.swift:44–45`, `JournalCurve.swift:44–52`, `JournalBookPanels.swift:37–38` · `JournalPage.kt:56–62`, `JournalCurve.kt:51–56`, `JournalBookPanels.kt:119–125`

For a year with time, pages and finishes, Swift requests the summary in Reading time, Days and both curves. Each call rebuilds a day dictionary and sorts days for the longest run (`JournalReadingModel.swift:82–105`, `JournalOverviewModel.swift:29–38`). Even Time by month computes the unused summary. Finished also rebuilds the all-title index in its body. Kotlin remembers these results across recompositions. Cache the summary per derived period and local day, and the finished rows and chart data per derived period. Extend the computation counters to cover these paths. This cost occurs on view evaluation, with no evidence of a per-frame panel redraw.

### 11. Medium · Faded future page labels can miss the contrast minimum

`JournalCurve.swift:58–65`, `LoopLight.swift:18,25–27`, `AppJournalLight.swift:65–80`, `LoopLightTest.swift:29–39` · `JournalCurve.kt:156–166,198`, `JournalPanelLight.kt:21–24`

Both platforms dim future labels a second time. For a 31-day month before the 29th, the “29” uses white at `0.82 × 0.6 = 0.492` opacity. With a 361 × 240 pt Pages panel at rest, sample the label slot at (315, 212). The diagonal base plus roughly 9.5% shine gives sRGB near (78, 26, 57). Using the contrast test’s compositing method gives **4.40∶1**, below the Journal rule of 4.5∶1. The test only checks full quiet ink. Use a contrast-safe future ink and check the composed label at the glow extremes. This is a calculated example, not a sampled device pixel.

### 12. Medium · The accessibility render checks pass when content is clipped

`JournalScreenRendersAddedTest.swift:180–212`, `LoopJournalReviewTests.swift:34–46,67–83` · `JournalBookPanels.kt:94–103`, `JournalTimePanel.kt:120–132`

At Accessibility 2 the test forces a 1,550 pt frame, clips it, then requires at least 1,550 pt. A missing lower panel or clipped figure can still pass the color-count check. The separate ratings captures only assert the dimensions of the host window. Kotlin explicitly stacks amounts and days and moves the pace below the total. Measure unconstrained panel content and verify text bounds or compare individual panel snapshots at narrow widths and the largest accessibility size. Include a multi-digit histogram count and a long time under a cover.

### 13. Low · The day sheet drops the year (existing)

`JournalScreen.swift:32`, `JournalSheet.swift:87–90`, `JournalOverviewModel.swift:15–17` · `JournalSheet.kt:170–179`, `JournalOverviewModel.kt:60–62`

Open 17 October 2026. Kotlin titles the sheet “17 October 2026”. Swift provides no sheet title and reuses the cell description “Saturday 17 October”. The year disappears while browsing historical entries. Use a dedicated full-date heading including the year and keep the weekday label for calendar accessibility.

### 14. Low · The new cover sizing test exercises an unused function

`JournalPanelsTest.swift:18–22`, `JournalCovers.swift:4–7,29–42`, `AppJournalMetrics.swift:38–40` · `JournalPanelsTest.kt:26–31`, `JournalCovers.kt:107–116,129–134`

Kotlin calls the tested column helper for non-Compact widths. Swift has no production caller. Changing the phone row to show 13 books, or shrinking its tiles below 116 pt, can leave all three assertions green. Test the actual Compact row’s width and 12-item cap with 13 titles. Remove the unused helper if the tablet policy remains out of scope.

## Test accounting

The current Journal unit suite has 106 Kotlin cases. The agreed exclusions leave 105 for this static comparison. The table counts Kotlin cases by the coverage their Swift counterparts provide.

| Suite | Faithful | Weakened | Missing |
|---|---:|---:|---:|
| Journal unit cases in the brief | 104 | 1 | 0 |
| LoopLight unit cases | 3 | 0 | 0 |
| Android instrumented rating cases, separate from unit tests | 0 | 5 | 0 |

The weakened unit case is the two-book restore in finding 2. The column helper assertions match Kotlin literally, so they count as ported despite the production gap in finding 14. All five existing `JournalRatingEditorComposeTest.swift:4–50` adaptations invoke owner methods instead of injecting touches or inspecting the mounted semantics tree as in `JournalRatingEditorComposeTest.kt:28–173`. They cannot catch disconnected gestures or actions. The added Swift palette test covers explicit High Contrast and Paper. Legacy period decoding and the overview, reading and calendar counters remain covered.

## Scope and limits

I traced period switching, arrow limits, month and day selection, panel destinations, Back, library opening, pending removal, loading, list filtering, rating buckets, durations and grouped counts. The year uses a Canvas per month. The light timeline is confined to the background and gated by visibility, scene, ambient activity and Reduce Motion. The breakdown and list presenters sit outside the panel palette. Both explicit identifiers remain in source.

I did not verify physical taps, native sheet transitions, VoiceOver output, Dynamic Type clipping, actual cover requests, frame rate or offscreen suspension on a device. The scoped code checks the effective palette’s high-contrast flag. Whether iOS Increase Contrast sets that flag upstream remains unverified. I excluded the four agreed Kotlin changes and other agents’ iOS files. I did not repeat the coder’s reported runs.

Only `reviews/loop-journal.md` was added. Scoped `git diff HEAD --check` produced no diagnostics. Suggested plan status — Compact Journal reviewed, changes requested, device checks pending.
