import Foundation
import Observation
import SwiftUI
import Synchronization
import Testing
import YabaiUI
@testable import FeatureJournal

@MainActor struct JournalScreenRound2RegressionTest {
  @Test func yearCalendarAndRepeatedReadsComputeOncePerKey() throws {
    let books = (0..<52).map { localBook("book-\($0)") }
    let calendar = calendarIn(journalTestZone)
    let sessions = (0..<365).map { index in
      let end = journalMillis(calendar.date(byAdding: .day, value: index, to: journalDate(jDate(1, 1, 12)))!)
      return jSession("s-\(index)", item: books[index % books.count], start: end - 30 * 60_000, end: end)
    }
    let snapshot = JournalStateComputer(nowEpochMillis: { jDate(12, 31) }).snapshot(events: [], sessions: sessions,
      entries: [], catalogItemsById: ModelStringMap(books.map { ($0.id, $0) }), timeZone: journalTestZone)
    let state = JournalScreenState(snapshot: snapshot,
      saved: .init(selectedMonth: jDate(1, 1), selectedYear: jDate(1, 1), yearSelected: true),
      time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(12, 31, 12) }))
    var summaries = 0, finished = 0, charts = 0
    var overviews = 0, readings = 0, calendars = 0
    state.onOverviewComputed = { overviews += 1 }
    state.onReadingComputed = { readings += 1 }
    state.onCalendarComputed = { calendars += 1 }
    state.onSummaryComputed = { summaries += 1 }
    state.onFinishedComputed = { finished += 1 }
    state.onChartsComputed = { charts += 1 }
    func readRepeatedly(expected: Int) {
      for _ in 0..<3 {
        _ = state.summary
        _ = state.finishedTitles
        _ = state.pagesChart
        _ = state.monthsChart
      }
      #expect(summaries == expected)
      #expect(finished == expected)
      #expect(charts == expected)
      for _ in 0..<3 { _ = state.overview; _ = state.reading; _ = state.reading.coverItems; _ = state.calendarData }
      #expect(overviews == expected)
      #expect(readings == expected)
      #expect(calendars == expected)
    }
    // The production year panel draws all twelve months, including the 365 day lookups.
    let renderer = ImageRenderer(content: JournalReadingDaysPanel(state: state).frame(width: 393)
      .fixedSize(horizontal: false, vertical: true).appTheme(DesignTokens.graphite))
    #expect(renderer.cgImage != nil)
    #expect(state.overview.activityDays.count == 365)
    #expect(state.calendarData.maxValue == 30)
    for day in state.overview.activityDays {
      #expect(state.calendarData.activity(day.localDayKey) == day)
    }
    readRepeatedly(expected: 1)
    state.pages = [.finished(waitingOnly: false)]
    state.update(snapshot); state.sourceOrder = [] // Equal keys and presentation state do not invalidate.
    readRepeatedly(expected: 1)
    state.sourceOrder = [.LOCAL, .GRIMMORY]
    readRepeatedly(expected: 2)
    state.update(snapshot.copy { $0.events.append(jEvent("extra", item: books[0], at: jDate(1, 2))) })
    readRepeatedly(expected: 3)
    state.selectYear(false) // Same January timestamp; only the period key changes.
    readRepeatedly(expected: 4)
    state.select(jDate(2, 1))
    readRepeatedly(expected: 5)
    state.time.timeZone = TimeZone(secondsFromGMT: 0)!
    readRepeatedly(expected: 6)
    #expect(summaries == 6 && finished == 6 && charts == 6)
  }

  @Test func midnightRefreshesOnlySummaryWithinPeriod() async throws {
    let now = Mutex(jDate(10, 25, 23))
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { now.withLock { $0 } },
                                       sleep: { _ in throw CancellationError() })
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: time)
    var summaries = 0, finished = 0, charts = 0
    state.onSummaryComputed = { summaries += 1 }
    state.onFinishedComputed = { finished += 1 }
    state.onChartsComputed = { charts += 1 }
    #expect(state.summary.daysSoFar == 25)
    #expect(state.finishedTitles.count == 1)
    #expect(state.pagesChart != nil)
    now.withLock { $0 = jDate(10, 26) }
    do { try await time.run() } catch is CancellationError {}
    #expect(state.summary.daysSoFar == 26)
    #expect(state.finishedTitles.count == 1)
    #expect(state.pagesChart != nil)
    #expect(summaries == 2 && finished == 1 && charts == 1)
  }

  @Test(arguments: [false, true]) func clockReconcilesBeforeFirstSleep(reentry: Bool) async throws {
    var clock = jDate(10, 31, 23, 59)
    var delays: [Int64] = []
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { clock }, sleep: { delay in
      delays.append(delay)
      throw CancellationError()
    })
    let state = JournalScreenState(snapshot: JournalSnapshot(events: [jEvent(at: jDate(10, 1))]), time: time)
    func enter() async throws {
      do { try await time.run(); Issue.record("Expected cancelling sleep") }
      catch is CancellationError { }
    }
    if reentry { try await enter(); #expect(delays == [60_000]) }
    #expect(!state.canNext)
    clock = jDate(11, 1, 9)
    try await enter()
    #expect(time.now == clock)
    #expect(state.selected == jDate(10, 1))
    #expect(state.canNext)
    #expect(delays.last == 54_000_000)
    // Same local day: no write/observation notification just because the task starts again.
    let updates = Mutex(0)
    withObservationTracking { _ = time.now } onChange: { updates.withLock { $0 += 1 } }
    clock = jDate(11, 1, 10)
    try await enter()
    #expect(time.now == jDate(11, 1, 9))
    #expect(updates.withLock { $0 } == 0)
    #expect(delays.last == 50_400_000)
    print("CLOCK: reentry=\(reentry), November published before sleep, October selected, Next enabled; delays=\(delays), same-day writes=\(updates.withLock { $0 })")
  }

  @Test func januaryYearJanuaryKeepsReadingAndFinished() {
    let snapshot = januarySnapshot()
    let state = JournalScreenState(snapshot: snapshot,
      time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(1, 25) }))
    #expect(state.reading.read.count == 9 && state.reading.opened.count == 1)
    for year in [false, true, false] {
      state.selectYear(year)
      #expect(state.selected == jDate(1, 1))
      #expect(state.overview.finishedItems.count == 1)
      let slots = state.rows(hasLists: false).flatMap { $0.flatMap(\.slots) }
      #expect(slots.contains(.Finished) && slots.contains(.WhatYouRead) && slots.contains(.Ratings))
      #expect(!slots.contains(.MostRead))
      #expect(state.reading.coverItems.count == 9)
      #expect(state.reading.opened.count == 1)
    }
    state.update(JournalSnapshot())
    #expect(state.reading.coverItems.isEmpty)
    state.update(snapshot)
    #expect(state.reading.coverItems.count == 9)
  }

  private func januarySnapshot() -> JournalSnapshot {
    let books = (0..<9).map { localBook("read-\($0)") } + [localBook("short")]
    let sessions = books.enumerated().map { index, book in
      jSession("s-\(index)", item: book, start: jDate(1, 20, 12) - Int64(index == 9 ? 1 : 30) * 60_000,
        end: jDate(1, 20, 12), from: 1, to: index == 9 ? 1 : 10)
    }
    return JournalStateComputer(nowEpochMillis: { jDate(1, 25) }).snapshot(
      events: [jEvent("finish", item: books[0], type: .FINISHED, at: jDate(1, 20, 12))],
      sessions: sessions, entries: [], catalogItemsById: ModelStringMap(books.map { ($0.id, $0) }), timeZone: journalTestZone)
  }
}
