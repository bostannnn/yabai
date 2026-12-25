import Foundation
import Testing
@testable import FeatureJournal

@MainActor struct JournalScreenOwnersAddedTest {
  @Test func addedDragAwayAndBackStillCommitsInsteadOfClearing() {
    let rating = JournalRatingEditorState(selectedRating: 9)
    let origin = CGPoint(x: 220, y: 20)
    rating.drag(to: CGPoint(x: 100, y: 20), from: origin, slot: 46, gap: 6)
    rating.drag(to: origin, from: origin, slot: 46, gap: 6)
    #expect(rating.movedPastTouchSlop)
    rating.releaseDrag()
    #expect(rating.selectedRating == 9)
    #expect(!rating.movedPastTouchSlop)
    rating.drag(to: CGPoint(x: 100, y: 20), from: origin, slot: 46, gap: 6)
    rating.cancelPreview()
    #expect(!rating.movedPastTouchSlop && rating.previewRating == nil)
  }
  @Test func addedPeriodAndSavedState() throws {
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 20) })
    let state = JournalScreenState(snapshot: JournalSnapshot(events: [jEvent(at: jDate(9, 1))]), time: time)
    state.shift(-1); #expect(state.selected == jDate(9, 1))
    state.selectYear(true); #expect(state.selected == jDate(1, 1))
    state.selectYear(false); #expect(state.selected == jDate(9, 1))
    let saved = try JSONDecoder().decode(JournalScreenSavedState.self, from: JSONEncoder().encode(state.saved))
    #expect(saved == state.saved)
    state.openDay(jDay(3)); #expect(state.pages == [.day(jDay(3))])
    let legacy = Data(#"{"selectedMonth":1,"selectedYear":2,"yearSelected":true,"showAll":true,"showOpened":true}"#.utf8)
    let old = try JSONDecoder().decode(JournalScreenSavedState.self, from: legacy)
    #expect(old == .init(selectedMonth: 1, selectedYear: 2, yearSelected: true))
    state.shift(1)
    #expect(state.selected == jDate(10, 1))
  }
  @Test func addedReviewStateResetAndRestore() {
    let owner = JournalReviewOwner(itemId: "one", initialRating: 4, initialReviewText: "old")
    owner.state.reviewText = "draft"
    owner.update(itemId: "one", initialRating: 4, initialReviewText: "old")
    #expect(owner.state.reviewText == "draft")
    #expect(JournalReviewState(saved: owner.state.saved).reviewText == "draft")
    owner.update(itemId: "two", initialRating: nil, initialReviewText: "")
    #expect(owner.state.reviewText.isEmpty)
  }
  @Test func ratingSaveKeepsNewerDraftThroughReadNext() {
    var writes: [(Int?, String)] = []
    let state = JournalFinishedState(onSave: { writes.append(($0, $1)) }, onClose: { _ in })
    state.updateEntry(rating: 4, reviewText: "Earlier review")
    #expect(state.review.reviewText == "Earlier review")
    state.selectRating(8)
    state.review.reviewText = "Still typing"
    state.updateEntry(rating: 8, reviewText: "Earlier review")
    state.requestClose(.readNext)
    state.didDismiss()
    #expect(writes.last?.0 == 8)
    #expect(writes.last?.1 == "Still typing")
  }
  @Test func journalSnapshotPreservesDraftAndUpdatesUneditedFields() {
    let owner = JournalReviewOwner(itemId: "one", initialRating: nil, initialReviewText: "")
    owner.state.reviewText = "New text"
    owner.update(itemId: "one", initialRating: 6, initialReviewText: "")
    #expect(owner.state.reviewText == "New text")
    #expect(owner.state.selectedRating == 6)
    owner.update(itemId: "one", initialRating: 6, initialReviewText: "New text")
    owner.update(itemId: "one", initialRating: 7, initialReviewText: "Synced text")
    #expect(owner.state.reviewText == "New text")
    #expect(owner.state.selectedRating == 7)
    #expect(journalReviewHint(.LOCAL) == nil)
    #expect(journalReviewHint(.KAVITA) != nil)
    #expect(journalReviewHint(.GRIMMORY) != nil)
  }
  @Test func addedFinishedEveryCloseSavesOnce() {
    for outcome: JournalFinishedCloseOutcome in [.dismiss, .backToLibrary, .backToList, .readNext] {
      var writes: [(Int?, String)] = []; var closed: [JournalFinishedCloseOutcome] = []
      let state = JournalFinishedState(onSave: { writes.append(($0, $1)) }, onClose: { closed.append($0) })
      state.selectRating(9); state.selectRating(nil); state.review.reviewText = "private note"
      state.requestClose(outcome); state.didDismiss(); state.didDismiss()
      #expect(writes.count == 3); #expect(writes.last?.1 == "private note"); #expect(closed == [outcome])
    }
  }
  @Test func addedFinishedButtonsAndReduceMotion() async throws {
    let alone = JournalFinishedState(onSave: { _, _ in }, onClose: { _ in })
    #expect(alone.buttons == ["Back to library"])
    let next = JournalFinishedNext(item: testBook, title: "Next", label: "Up next")
    let list = JournalFinishedState(next: next, fromList: true, onSave: { _, _ in }, onClose: { _ in })
    #expect(list.buttons == ["Back to the list", "Read next"])
    try await list.appear(reduceMotion: true, sleep: { _ in Issue.record("must not sleep") })
    #expect(list.coverShown)
    let stars = JournalRatingEditorState()
    try await stars.appear(animate: true, reduceMotion: true, sleep: { _ in Issue.record("must not sleep") })
    #expect(stars.appearedStars == 5)
  }
  @Test func addedManualClockTick() async throws {
    var now = jDate(10, 20, 23, 59); var sleeps = 0
    let state = JournalCurrentTimeState(timeZone: journalTestZone, clock: { now }, sleep: { delay in
      sleeps += 1
      if sleeps > 1 { throw CancellationError() }
      #expect(delay == 60_000); now += delay
    })
    do { try await state.run() } catch is CancellationError { }
    #expect(state.now == jDate(10, 21))
  }
  @Test func daySheetKeepsYearAndCalendarKeepsWeekday() {
    let day = jDay(17)
    #expect(day.sheetTitle == "17 October 2026")
    #expect(journalCellDescription(day, timeZone: journalTestZone) == "Saturday 17 October")
  }
  @Test func addedCalendarMondayPadding() {
    let cells = journalMonthCells(jDate(10, 1), timeZone: journalTestZone)
    #expect(cells.count == 35); #expect(cells.prefix(3).allSatisfy { $0 == nil }); #expect(cells[3]?.dayOfMonth == 1)
  }
}

extension JournalScreenOwnersAddedTest {
  @Test func addedReadingCoversAndShortVisits() throws {
    let snapshot = journalScreenSnapshot()
    let state = JournalScreenState(snapshot: snapshot, time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    #expect(state.reading.read.count == 8)
    #expect(state.reading.coverItems.count == 8)
    #expect(state.reading.coverItems.map(\.readingMillis) == state.reading.coverItems.map(\.readingMillis).sorted(by: >))
    #expect(state.reading.opened.map(\.summary.item.itemId) == ["short"])
    let saved = try JSONDecoder().decode(JournalScreenSavedState.self, from: JSONEncoder().encode(state.saved))
    let restored = JournalScreenState(snapshot: snapshot, saved: saved, time: state.time)
    #expect(restored.reading.coverItems.count == 8)
    restored.selectYear(true); #expect(restored.reading.coverItems.count == 8)
  }
  @Test func removalWaitsForSheetDismissalAndDoesNotReplay() {
    let state = JournalScreenState(snapshot: journalScreenSnapshot())
    state.openItem("read-0")
    state.requestRemoval("read-0")
    #expect(state.pages.isEmpty && state.deleteItemId == nil)
    state.sheetDismissed()
    #expect(state.deleteItemId == "read-0")
    state.deleteItemId = nil
    state.sheetDismissed()
    #expect(state.deleteItemId == nil)

    state.openItem("read-0")
    state.requestRemoval("read-0")
    state.update(JournalSnapshot())
    state.sheetDismissed()
    #expect(state.deleteItemId == nil)
  }
  @Test func addedDaySheetWithSessionsAndEmptyDay() throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    let day = try #require(state.overview.activityDays.first { $0.dayOfMonth == 20 })
    let content = JournalDaySheetContent(day: day, overview: state.overview, timeZone: journalTestZone, onOpenItem: { _ in })
    #expect(content.entries.count == 9)
    #expect(content.entries.first?.summary.item.itemId == "read-0")
    #expect(content.entries.first?.finishedAtEpochMillis != nil)
    #expect(content.entries.reduce(0) { $0 + $1.readingMillis } == 189 * 60_000)
    #expect(journalDaySummary(day, content.entries).contains("1 finished"))
    #expect(journalDaySummary(day, content.entries).contains("3 h 9 min"))
    #expect(content.entries.first?.line(timeZone: journalTestZone).contains("Finished 12:00") == true)
    let empty = JournalDaySheetContent(day: jDay(21, pages: 0, events: 0), overview: state.overview, timeZone: journalTestZone, onOpenItem: { _ in })
    #expect(empty.entries.isEmpty); #expect(journalDaySummary(empty.day, empty.entries).isEmpty)
  }
  @Test func doneDismissesTheWholeBookStackAndBackPopsOnePage() throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot())
    let sheet = JournalSheet(state: state, onSave: { _, _, _ in }, onOpenInLibrary: nil)
    state.pages = [.finished(waitingOnly: false)]
    #expect(sheet.doneAction == nil)
    state.openItem("read-0")
    state.back()
    #expect(state.pages == [.finished(waitingOnly: false)])
    state.openItem("read-0")
    let done = try #require(sheet.doneAction)
    done()
    #expect(state.pages.isEmpty)
    #expect(sheet.doneAction == nil)
  }
  @Test func addedEmptyGroupsAndMissingItemNavigation() throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(11, 25) }))
    #expect(state.overview.isEmpty); #expect(state.emptyTarget == jDate(10, 20, 12))
    state.select(try #require(state.emptyTarget)); #expect(!state.overview.isEmpty)
    state.openDay(jDay(20)); state.openItem("read-0"); state.back(); #expect(state.pages.count == 1)
    state.openItem("read-0"); state.update(JournalSnapshot()); #expect(state.pages == [.day(jDay(20))])
    state.pages = [.item("gone")]; state.dismissMissingItem(); #expect(state.pages.isEmpty)
    state.selectYear(true)
    #expect(state.rows(hasLists: false).flatMap { $0.flatMap(\.slots) } == [.ReadingDays])
    #expect(state.rows(hasLists: true).flatMap { $0.flatMap(\.slots) } == [.ReadingDays, .Lists])
  }
  @Test func addedAmountFallbackAndCompactDetails() throws {
    let item = localBook("remote pages")
    let event = jEvent(item: item, type: .CONTINUED, fromPage: 10, page: 30, at: jDate(10, 20))
    let entry = try #require(jOverview(active: [jSummary(item.id, events: [event])]).whatYouRead(timeZone: journalTestZone).read.first)
    #expect(entry.amount == "20 pages"); #expect(entry.browserLine(withTime: false, timeZone: journalTestZone) == "1 day"); #expect(entry.readingDays == 1)
    let glance = try #require(jOverview(active: [jSummary("short", sessions: [minuteSession("short", jDate(10, 20), 1)])]).whatYouRead(timeZone: journalTestZone).opened.first)
    #expect(glance.amount == "1 min")
  }
  @Test func addedFinishedSavePolicyAndPassiveDismissal() {
    var writes: [(Int?, String)] = []; var outcomes: [JournalFinishedCloseOutcome] = []
    let empty = JournalFinishedState(onSave: { writes.append(($0, $1)) }, onClose: { outcomes.append($0) })
    empty.didDismiss(); #expect(writes.isEmpty); #expect(outcomes == [.dismiss])
    let cleared = JournalFinishedState(initialRating: 9, initialReviewText: "old note", onSave: { writes.append(($0, $1)) }, onClose: { outcomes.append($0) })
    cleared.selectRating(nil); cleared.review.reviewText = ""; cleared.didDismiss()
    #expect(writes.count == 2); #expect(writes.last?.0 == nil); #expect(writes.last?.1 == "")
    let blank = JournalFinishedState(onSave: { _, _ in Issue.record("Blank untouched review must not be persisted") }, onClose: { _ in })
    blank.review.reviewText = " \n "; blank.didDismiss()
  }
  @Test func addedFinishedFocusSavedStateAndCloseOrdering() throws {
    var events: [String] = []
    let state = JournalFinishedState(onSave: { _, note in events.append(note) }, onClose: { _ in events.append("closed") })
    #expect(!state.noteOpen && !state.focusNote)
    state.openNote(); #expect(state.noteOpen && state.focusNote)
    state.noteFocusChanged(true); #expect(!state.focusNote)
    state.review.reviewText = " draft "
    let saved = try JSONDecoder().decode(JournalFinishedSavedState.self, from: JSONEncoder().encode(state.saved))
    let restored = JournalFinishedState(saved: saved, onSave: { _, _ in }, onClose: { _ in })
    #expect(restored.noteOpen && !restored.focusNote); #expect(restored.review.reviewText == " draft ")
    state.requestClose(.backToLibrary); state.requestClose(.dismiss); #expect(events.isEmpty)
    state.didDismiss(); #expect(events == [" draft ", "closed"]); #expect(state.closeOutcome == .backToLibrary)
  }
  @Test func addedRatingCancellationFeedbackAndEntranceClock() async throws {
    var writes: [Int?] = []
    let rating = JournalRatingEditorState(selectedRating: 9) { writes.append($0) }
    rating.updatePreview(offsetX: 100, slot: 46, gap: 6)
    rating.updatePreview(offsetX: 100, slot: 46, gap: 6)
    #expect(rating.feedbackGeneration == 1)
    rating.cancelPreview(); #expect(rating.previewRating == nil && rating.feedbackRating == nil)
    #expect(writes.isEmpty && rating.selectedRating == 9)
    var elapsed: Int64 = 0
    try await rating.appear(animate: true, reduceMotion: false) { delay in
      #expect(rating.appearedStars == (elapsed < 220 ? 0 : Int((elapsed - 220) / 50 + 1)))
      elapsed += delay
    }
    #expect(elapsed == 420 && rating.appearedStars == 5)
    let finished = JournalFinishedState(onSave: { _, _ in }, onClose: { _ in })
    try await finished.appear(reduceMotion: false) { delay in #expect(delay == 60); #expect(!finished.coverShown) }
    #expect(finished.coverShown)
    let interrupted = JournalRatingEditorState()
    do { try await interrupted.appear(animate: true, reduceMotion: false) { _ in throw CancellationError() }; Issue.record("Expected cancellation") }
    catch is CancellationError { #expect(interrupted.appearedStars == 0) }
  }
  @Test func addedItemReviewResetSaveAndActivityLine() throws {
    let summary = try #require(journalScreenSnapshot().itemSummaries.first { $0.item.itemId == "read-0" })
    var writes: [(Int?, String)] = []
    let state = JournalItemPageState(summary: summary, onSave: { _, rating, note in writes.append((rating, note)) })
    state.review.state.reviewText = " note "
    state.rating.select(9)
    #expect(writes.count == 1 && writes[0].0 == 9 && writes[0].1 == "note")
    state.saveNote(); #expect(writes.count == 2)
    state.update(summary, onSave: { _, _, _ in }); #expect(state.review.state.reviewText == " note ")
    let updated = JournalItemSummary(item: summary.item, events: summary.events, sessions: summary.sessions,
      entry: localBook("read-0").toJournalEntry(rating: 8, reviewText: "server", reviewedAtEpochMillis: nil, updatedAtEpochMillis: jDate(10, 20)))
    state.update(updated, onSave: { _, _, _ in })
    #expect(state.review.state.reviewText == " note " && state.rating.selectedRating == 9)
    #expect(journalItemActivityLine(summary).contains("1 session"))
  }
  @Test(arguments: [10, nil] as [Int?])
  func olderSaveCannotReplaceLatestRatingOrText(latest: Int?) throws {
    let summary = try #require(journalScreenSnapshot().itemSummaries.first { $0.item.itemId == "read-0" })
    var writes: [(Int?, String)] = []
    let save: (JournalItemRef, Int?, String) -> Void = { _, rating, note in writes.append((rating, note)) }
    let page = JournalItemPageState(summary: summary, onSave: save)
    page.review.state.reviewText = "A"
    page.rating.select(6)
    page.review.state.reviewText = "AB"
    page.rating.select(latest)
    try #require(writes.count == 2)
    for (rating, text) in [writes[0], writes[1], writes[0]] {
      var echo = summary
      echo.entry = localBook("read-0").toJournalEntry(rating: rating, reviewText: text,
        reviewedAtEpochMillis: nil, updatedAtEpochMillis: jDate(10, 20))
      page.update(echo, onSave: save)
      #expect(page.rating.selectedRating == latest)
      #expect(page.review.state.selectedRating == latest)
      #expect(page.review.state.reviewText == "AB")
    }
    page.saveNote()
    #expect(writes.last?.1 == "AB")
    #expect(writes.last?.0 == latest)
  }
  @Test func ratingEchoDoesNotReplaceNewTypingOnItemPage() throws {
    let summary = try #require(journalScreenSnapshot().itemSummaries.first { $0.item.itemId == "read-0" })
    let state = JournalItemPageState(summary: summary, onSave: { _, _, _ in })
    state.review.state.reviewText = "Draft"
    state.selectRating(7)
    state.review.state.reviewText = "Draft in progress"
    let saved = localBook("read-0").toJournalEntry(
      rating: 7, reviewText: "Draft", reviewedAtEpochMillis: nil, updatedAtEpochMillis: jDate(10, 20))
    var written = ""
    state.update(JournalItemSummary(item: summary.item, events: summary.events, sessions: summary.sessions,
      entry: saved), onSave: { _, _, text in written = text })
    state.saveNote()
    #expect(written == "Draft in progress")
  }
  @Test func addedChartHighlightsLabelsAndCalendarDescription() throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    #expect(journalReadingHoursLabel(state.hours) == "Mostly around 11:00")
    #expect(state.hours.max { $0.totalMillis < $1.totalMillis }?.key == 11)
    let pages = try #require(JournalChartData.pages(state.overview, timeZone: journalTestZone))
    #expect(pages.labels.compactMap { $0 } == ["1", "8", "15", "22", "29"])
    #expect(pages.summary.hasPrefix("Most on Tue 20 Oct · "))
    state.selectYear(true)
    let time = try #require(JournalChartData.time(state.overview))
    #expect(time.summary == "Most in October · 3 h 9 min")
    #expect(time.labels.compactMap { $0 }.joined() == "JFMAMJJASOND")
    #expect(journalCellDescription(jDay(20, finished: 1, millis: 60_000)) == "Tuesday 20 October, 1 min, 1 finished")
  }
  @Test func addedGridRoundingAndStackSizing() {
    let row = JournalSplitRowPolicy(weights: [7, 5], gap: 16)
    #expect(row.widths(total: 881, count: 2) == [504, 361])
    #expect(row.widths(total: 1, count: 0).isEmpty)
    #expect(row.rowHeight(totalWidth: 881, count: 2) { _, width in width / 2 } == 252)
    #expect(row.intrinsicWidth([100, 200]) == 316)
    let stack = JournalStackPolicy(gap: 16)
    let stretched = stack.measure(heights: [72, 90], minimum: 201)
    #expect(stretched.height == 201 && stretched.children == [83, 102])
    let short = stack.measure(heights: [72, 90], maximum: 100)
    #expect(short.height == 100 && short.children == [72, 90]) // Kotlin never shrinks the children.
    #expect(stack.measure(heights: []).children.isEmpty)
    #expect(journalFinishedCardLayout(windowWidth: 687) == .Card)
    #expect(journalFinishedCardLayout(windowWidth: 688) == .Beside)
  }
}

/// Deterministic production-owner inputs: eight real reads and a one-minute visit, with one finish.
func journalScreenSnapshot() -> JournalSnapshot {
  let books = (0..<8).map { localBook("read-\($0)") } + [localBook("short")]
  let sessions = books.enumerated().map { index, book in
    jSession("s-\(index)", item: book, start: jDate(10, 20, 12) - Int64(index == 8 ? 1 : 34 - index * 3) * 60_000,
      end: jDate(10, 20, 12), from: 1, to: index == 8 ? 1 : 10)
  }
  let finish = jEvent("finish", item: books[0], type: .FINISHED, fromPage: 1, page: 10, at: jDate(10, 20, 12))
  return JournalStateComputer(nowEpochMillis: { jDate(10, 25) })
    .snapshot(events: [finish], sessions: sessions, entries: [], catalogItemsById: ModelStringMap(books.map { ($0.id, $0) }), timeZone: journalTestZone)
}
