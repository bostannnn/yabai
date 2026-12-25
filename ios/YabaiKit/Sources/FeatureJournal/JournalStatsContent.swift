import CoreModel
import Foundation
import Observation

public struct JournalScreenSavedState: Codable, Hashable, Sendable {
  public var selectedMonth: Int64
  public var selectedYear: Int64
  public var yearSelected: Bool
  public init(selectedMonth: Int64, selectedYear: Int64, yearSelected: Bool = false) {
    self.selectedMonth = selectedMonth; self.selectedYear = selectedYear; self.yearSelected = yearSelected
  }
}
public enum JournalSheetPage: Hashable, Sendable {
  case day(JournalActivityDay), item(String), name(JournalMostReadGroup, JournalFacetRow), allNames(JournalMostReadGroup), finished(waitingOnly: Bool)
  case ratings, readingTime, stacks
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case let (.day(a), .day(b)): a == b
    case let (.item(a), .item(b)): textKey(a) == textKey(b)
    case let (.name(a, ar), .name(b, br)): a == b && ar == br
    case let (.allNames(a), .allNames(b)): a == b
    case let (.finished(a), .finished(b)): a == b
    case (.ratings, .ratings), (.readingTime, .readingTime), (.stacks, .stacks): true
    default: false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .day(let day): hasher.combine(0); hasher.combine(day)
    case .item(let id): hasher.combine(1); hasher.combine(textKey(id))
    case .name(let group, let row): hasher.combine(2); hasher.combine(group); hasher.combine(row)
    case .allNames(let group): hasher.combine(3); hasher.combine(group)
    case .finished(let waiting): hasher.combine(4); hasher.combine(waiting)
    case .ratings: hasher.combine(5)
    case .readingTime: hasher.combine(6)
    case .stacks: hasher.combine(7)
    }
  }

}
@MainActor @Observable public final class JournalScreenState {
  // Internal instrumentation for deterministic recomputation regressions.
  @ObservationIgnored var onOverviewComputed: (() -> Void)?
  @ObservationIgnored var onReadingComputed: (() -> Void)?
  @ObservationIgnored var onCalendarComputed: (() -> Void)?
  @ObservationIgnored var onSummaryComputed: (() -> Void)?
  @ObservationIgnored var onFinishedComputed: (() -> Void)?
  @ObservationIgnored var onChartsComputed: (() -> Void)?
  @ObservationIgnored private var derived: JournalStatsDerivedState?
  @ObservationIgnored private var derivedKey: JournalStatsDerivedKey?
  public private(set) var snapshot: JournalSnapshot
  public private(set) var saved: JournalScreenSavedState
  public var pages: [JournalSheetPage] = []
  public var deleteItemId: String?
  private var pendingRemoval: String?
  public let time: JournalCurrentTimeState
  public var sourceOrder: [SourceType]
  public init(snapshot: JournalSnapshot, sourceOrder: [SourceType] = [], saved: JournalScreenSavedState? = nil, time: JournalCurrentTimeState = JournalCurrentTimeState()) {
    self.snapshot = snapshot; self.sourceOrder = sourceOrder; self.time = time
    self.saved = saved ?? .init(selectedMonth: periodBounds(period: .MONTH, nowEpochMillis: time.now, timeZone: time.timeZone).0, selectedYear: periodBounds(period: .YEAR, nowEpochMillis: time.now, timeZone: time.timeZone).0)
    clampSelection()
  }
  public var period: JournalPeriod { saved.yearSelected ? .YEAR : .MONTH }
  public var selected: Int64 { saved.yearSelected ? saved.selectedYear : saved.selectedMonth }
  public var overview: JournalPeriodOverview { derivedState.overview }
  public var reading: JournalWhatYouRead { derivedState.reading }
  var hours: [JournalTimeBucket] { derivedState.hours }
  var calendarData: JournalCalendarData { derivedState.calendar }
  private var derivedState: JournalStatsDerivedState {
    // Observe the snapshot even on a cache hit. Compare it only at update(), not for every cell.
    let snapshot = snapshot
    let key = JournalStatsDerivedKey(period: period, selected: selected, sourceOrder: sourceOrder, timeZone: time.timeZone)
    if let derived, derivedKey == key { return derived }
    onOverviewComputed?()
    let overview = computePeriodOverview(snapshot: snapshot, period: key.period, referenceEpochMillis: key.selected, sourceOrder: key.sourceOrder, timeZone: key.timeZone)
    onReadingComputed?()
    let reading = overview.whatYouRead(timeZone: key.timeZone)
    onCalendarComputed?()
    let hours = overview.hourlyReading(snapshot.sessions, timeZone: key.timeZone)
    onFinishedComputed?()
    let finished = overview.finishedItems.isEmpty ? [] : overview.browserTitles(reading: reading, waitingOnly: false)
    onChartsComputed?()
    let pages = JournalChartData.pages(overview, timeZone: key.timeZone)
    let months = JournalChartData.time(overview)
    let result = JournalStatsDerivedState(finishedTitles: finished, pages: pages, months: months,
      hours: hours, overview: overview, reading: reading, calendar: JournalCalendarData(overview, timeZone: key.timeZone),
      ratings: overview.ratings(reading: reading),
      mostRead: overview.showsMostRead ? journalMostReadGroups(overview.topFacets, overview.mediaByItemId()) : [])
    derived = result; derivedKey = key
    return result
  }
  public var title: String { journalDateText(selected, period == .MONTH ? "MMMM yyyy" : "yyyy", time.timeZone) }
  public var first: Int64 { periodBounds(period: period, nowEpochMillis: snapshot.firstJournalAtEpochMillis() ?? time.now, timeZone: time.timeZone).0 }
  public var canPrevious: Bool { selected > first }
  public var canNext: Bool { selected < periodBounds(period: period, nowEpochMillis: time.now, timeZone: time.timeZone).0 }
  var ratings: JournalRatingsModel? { derivedState.ratings }
  var mostRead: [JournalMostReadGroup] { derivedState.mostRead }
  var finishedTitles: [JournalReadItem] { derivedState.finishedTitles }
  var pagesChart: JournalChartData? { derivedState.pages }
  var monthsChart: JournalChartData? { derivedState.months }
  var summary: JournalSummary {
    let period = derivedState
    let day = localDateKey(time.now, timeZone: time.timeZone)
    if let cached = period.summary, cached.day == day { return cached.value }
    onSummaryComputed?()
    let value = period.overview.summary(time.now, timeZone: time.timeZone)
    derived?.summary = (day, value)
    return value
  }
  public func update(_ snapshot: JournalSnapshot) {
    if self.snapshot != snapshot { derived = nil }
    self.snapshot = snapshot; clampSelection(); dismissMissingItem()
  }
  public func dismissMissingItem() {
    while case .item(let id) = pages.last,
      !snapshot.itemSummaries.contains(where: { textKey($0.item.itemId) == textKey(id) }) { pages.removeLast() }
  }
  public func back() { if pages.count > 1 { pages.removeLast() } }
  public func closeSheet() { pages = [] }
  func requestRemoval(_ id: String) {
    guard !pages.isEmpty, pendingRemoval == nil else { return }
    pendingRemoval = id
    closeSheet()
  }
  func sheetDismissed() {
    guard let id = pendingRemoval else { return }
    pendingRemoval = nil
    guard pages.isEmpty, snapshot.itemSummaries.contains(where: { textKey($0.item.itemId) == textKey(id) }) else { return }
    deleteItemId = id
  }
  public var periodName: String { journalDateText(selected, period == .MONTH ? "MMMM" : "yyyy", time.timeZone) }
  public var emptyTarget: Int64? {
    guard let last = snapshot.lastReadAtEpochMillis(), last < overview.periodStartEpochMillis || last >= overview.periodEndEpochMillis else { return nil }
    return last
  }
  public func rows(hasLists: Bool, wide: Bool = false) -> [[JournalCellLayout]] {
    let overview = overview, reading = reading
    var present: Set<JournalSlot> = [.ReadingDays]
    if snapshot.booksLoading || !reading.read.isEmpty || !reading.opened.isEmpty { present.insert(.WhatYouRead) }
    if overview.averageReadingTimeBuckets.contains(where: { $0.totalMillis > 0 }) {
      present.insert(.WhenYouRead)
      if period == .YEAR { present.insert(.TimeByMonth) }
    }
    if overview.activityDays.contains(where: { $0.pagesRead > 0 }) { present.insert(.Pages) }
    if !overview.finishedItems.isEmpty { present.insert(.Finished) }
    if hasLists { present.insert(.Lists) }
    if ratings != nil { present.insert(.Ratings) }
    if !mostRead.isEmpty { present.insert(.MostRead) }
    return journalLayout(month: period == .MONTH, wide: wide, present: present)
  }
  public func selectYear(_ year: Bool) {
    guard saved.yearSelected != year else { return }
    saved.yearSelected = year
  }
  public func select(_ millis: Int64) {
    let value = periodBounds(period: period, nowEpochMillis: millis, timeZone: time.timeZone).0
    guard value != selected else { return }
    if saved.yearSelected { saved.selectedYear = value } else { saved.selectedMonth = value }
  }
  public func shift(_ amount: Int) {
    guard amount < 0 ? canPrevious : canNext else { return }
    if let date = calendarIn(time.timeZone).date(byAdding: period == .MONTH ? .month : .year, value: amount, to: journalDate(selected)) { select(journalMillis(date)) }
  }
  public func openDay(_ day: JournalActivityDay) { pages = [.day(day)] }
  public func openItem(_ id: String) { pages.append(.item(id)) }
  public func clampSelection() {
    let at = snapshot.firstJournalAtEpochMillis() ?? time.now
    saved.selectedMonth = max(saved.selectedMonth, periodBounds(period: .MONTH, nowEpochMillis: at, timeZone: time.timeZone).0)
    saved.selectedYear = max(saved.selectedYear, periodBounds(period: .YEAR, nowEpochMillis: at, timeZone: time.timeZone).0)
  }
}

private struct JournalStatsDerivedKey: Equatable {
  let period: JournalPeriod
  let selected: Int64
  let sourceOrder: [SourceType]
  let timeZone: TimeZone
}
private struct JournalStatsDerivedState {
  var summary: (day: Int, value: JournalSummary)?
  let finishedTitles: [JournalReadItem]
  let pages: JournalChartData?
  let months: JournalChartData?
  let hours: [JournalTimeBucket]
  let overview: JournalPeriodOverview
  let reading: JournalWhatYouRead
  let calendar: JournalCalendarData
  let ratings: JournalRatingsModel?
  let mostRead: [JournalMostReadGroup]
}
