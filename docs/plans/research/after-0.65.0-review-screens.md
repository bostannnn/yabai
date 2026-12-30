**No BLOCKER found.** I found seven SHOULD FIX issues and three LATER issues in the joined screens code. The highest priorities are the BookOrbit-to-Journal boundary and incorrect reading totals.

I reviewed `0.65.0..HEAD` against the project rules, design system and both plans. This was a read-only review. I changed no files and ran no Gradle, emulator or network commands.

## SHOULD FIX

### 1. A completed BookOrbit book can appear to be reading again

`source/bookorbit/BookOrbitJournalMapping.kt:54–56`  
`feature/journal/JournalFinishes.kt:8`, `JournalRead.kt:53–66`, `JournalDaysMarks.kt:31`

**Reproduce:** Import a rated book with a completed attempt whose `startedOn` and `endedOn` are both 2 December, with no recorded sitting. Mark as read can produce exactly these dates.

Both events receive midnight timestamps. Sorting by ID puts `attempt:7` before `attempt:7:start`. The Journal closes the read, then creates another unfinished read from the start event.

**Visible result:** The reading log says “Reading”, the actual finish moves under Earlier read, its stars disappear, and Days can show “Reached 0%”. A finish-only date can also count as a reading day.

**Smallest fix:** Suppress the synthetic zero-position start for a date-only, same-day completion without reading evidence. Ensure a genuine start sorts before its own finish when timestamps tie.

### 2. Journal reconstructs comic pages from an unverified or different file

`source/bookorbit/BookOrbitSittings.kt:51–56`  
`feature/journal/JournalDailyPages.kt:19`, `JournalPagePositions.kt:36–40`, `JournalDaysModel.kt:123`, `JournalReadingLogModel.kt:77–84`

**Reproduce:** Pull a ten-minute CBZ session progressing from 10% to 40%. The archive length for that file is unavailable, but the catalogue supplies 500 pages. The unresolved-length case already exists in `BookOrbitPageHistoryTest.kt:103–110`.

The server lane correctly leaves the session length empty. The screens lane fills it back in from catalogue metadata.

**Visible result:** Days reports pages 50 to 200 and Pages counts 150 pages without knowing the actual file length. Reading pace can also be wrong.

**Smallest fix:** Preserve the distinction between an unresolved file-specific length and an ordinary missing page count. For the former, use percentages throughout Journal until the source resolves that file.

### 3. BookOrbit’s completion threshold invents pages read

`source/bookorbit/BookOrbitJournalMapping.kt:93–99`  
`feature/journal/JournalSittings.kt:17–20`, `JournalDailyPages.kt:63–68`

**Reproduce:** Set a library’s completion threshold to 90%. Pull a completed attempt with a ten-minute session progressing from 80% to 90% of a verified 100-page comic.

The imported finish carries a synthetic 100% endpoint. Journal replaces the session’s actual endpoint with it and extends the counted page range.

**Visible result:** Days reports pages 80 to 100. Pages counts 20 when the server recorded movement of 10.

**Smallest fix:** Extend a sitting only when the finish supplies evidence of additional movement. Keep status-only completion separate from the recorded session endpoint.

### 4. A mixed finished list changes month when switching servers

`feature/journal/JournalPeriodDisplay.kt:30–33`, `JournalScopedLists.kt:25–37,64–74`

**Reproduce:** Finish the BookOrbit member of a mixed list on 20 December. Read its final Grimmory member from 23:50 on 31 December through 00:20 on 1 January, finishing the list during that sitting.

**Visible result:** All and Grimmory can put the list in December. Switching to BookOrbit puts the same completed list in January because the closing sitting has already been filtered out.

This contradicts `docs/design/system/project/components/JournalScreen/README.md:9`. The book that finished the list determines its period.

**Smallest fix:** Resolve the list’s counted completion date once from the complete history, before filtering its members, covers and time by server. Keep the actual completion timestamp separately for the time cutoff.

### 5. All can show twice the reading time of the only server represented in a finished list

`feature/lists/FinishedLists.kt:43–59`  
`feature/journal/JournalScopedLists.kt:75–83`

**Reproduce:** Have two devices report fully overlapping 30-minute sessions for the same book. Finish a list containing that book later that afternoon. Have another server with unrelated history so the source tabs are available.

**Visible result:** Lists finished in All can show one hour. Selecting the book’s server shows 30 minutes. Reading time also shows 30 minutes.

The saved list sums raw durations. The new scoped calculation merges overlaps, while All normally returns the original saved total unchanged.

**Smallest fix:** Apply the same per-book overlap calculation when capturing a finished list. Correct existing totals where complete session history is available, preserving the stored fallback when history has been removed.

### 6. Journal loses its leading card when a refresh changes card heights

`core/ui-components/AppCardPileAnchor.kt:131–145`  
`feature/journal/JournalOverviewState.kt:98–105`, `JournalRatingsPanel.kt:64–73`

**Reproduce:** On a wide tablet, scroll a column until a card below Ratings leads. Keep the same set of panels and change Ratings from one rated title to two, or remove its last waiting cover through a rating sheet or sync.

**Visible result:** The content above the leading card changes height. On returning, the column stays at the old pixel distance and a different part of the pile leads.

The restoration check compares only pile count and width. A height change at the same width overwrites the remembered anchor before restoring it.

**Smallest fix:** Include the measured card heights or stop positions in the layout-change check. Restore the previous leading card and offset before recording the new measurement.

### 7. Rotating Lists through a two-column layout discards the third column’s position

`feature/lists/ListsColumnPlaces.kt:23–47`, `ListsColumnState.kt:114–135`, `ListsDeals.kt:41–51`

**Reproduce:** Open a long single-server drawer in three columns. Scroll the third column several screens down. Rotate or resize to two columns, allow the layout to settle, then return to three columns.

**Visible result:** The third column starts at the top. Its previous leading folder and offset have been discarded, even if the user never scrolled in the intermediate layout.

The folder assignments are stored by place and column count. Scroll positions are stored by place alone, and recording two columns truncates the previous three-column record.

**Smallest fix:** Key saved leads and neighbours by place and column count, as the assignments already are. Transfer the last touched folder by identity when entering a layout that has no saved position.

## LATER

### 8. Overlap across a finish can still double-count reading time

`feature/journal/JournalRead.kt:50–65`, `JournalSittings.kt:13–14`, `JournalCountedReading.kt:11,55–58`

**Reproduce:** One device records 10:00–10:40, with a finish at 10:30. Another starts the next read at 10:35 and records through 10:45. Both sessions are fully active.

**Visible result:** The Journal counts 50 minutes in 45 minutes of clock time. The five overlapping minutes survive because sessions are separated into reads before overlap is resolved.

**Smallest fix:** Allocate overlapping active time once per book across read boundaries, while retaining the separate reads for the log. This needs care because it affects the common calculation behind several panels.

### 9. An open Most read sheet retains stale server results

`feature/journal/JournalSheetPage.kt:17–20`, `JournalSheet.kt:95–98,203–235`, `JournalOverviewModel.kt:254–257`

**Reproduce:** Open Most read, then an author with two finished books. Let an in-flight BookOrbit refresh add a third finished book by that author in the selected period.

**Visible result:** The overview can update to three while the open author page continues showing two. The sheet retains the original group, count and item IDs. Closing and reopening corrects it.

**Smallest fix:** Store the facet identity and label in the sheet navigation state. Resolve the current group and row from the latest period model on each refresh.

### 10. Opening a day or reading log performs history-sized work during composition

`feature/journal/JournalDayPage.kt:34–35`, `JournalOverviewModel.kt:98–116`, `JournalCountedReading.kt:50–65`  
`feature/journal/JournalReadingLogPage.kt:67–70`, `JournalReadingLogModel.kt:34,58–65`

**Reproduce:** With several years of imported history, open a busy day in Year, then open a book with thousands of sittings. Let the Journal refresh while that sheet remains open.

The day calculation reconstructs reading across the period’s titles before selecting the day. The log constructs and formats all historical rows before taking the initial eight.

**Visible result:** Opening and refreshing these sheets can stall interaction on large histories. The work runs synchronously during composition. I could establish its growth from the code, but could not measure the delay.

**Smallest fix:** Prepare the day and log models on `Dispatchers.Default`, following `JournalPeriodDisplay.kt:28–35`. Defer formatting older log rows until the user expands them.

## What I could not judge by reading

- Actual frame times, memory pressure and the severity of the sheet delays on a large real journal.
- Independent flings, cross-column gestures and precise visual restoration during rotation and sheet transitions.
- Status-bar and navigation-bar clearance across device-specific insets, font sizes and navigation modes.
- TalkBack traversal and the behaviour of Remove animations.
- Persistence of the selected server across a real process restart.
- Live timing between automatic BookOrbit refresh, Room emissions, catalogue updates and active screen interactions.
- End-to-end behaviour against real BookOrbit, Grimmory and Kavita server responses.