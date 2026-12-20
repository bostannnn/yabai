import CoreModel
import Foundation
import Observation

public struct JournalScreenSavedState: Codable, Hashable, Sendable {
  public var selectedMonth: Int64
  public var selectedYear: Int64
  public var yearSelected: Bool
  public var showAll = false
  public var showOpened = false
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
    let result = JournalStatsDerivedState(hours: hours, overview: overview, reading: reading, calendar: JournalCalendarData(overview))
    derived = result; derivedKey = key
    return result
  }
  public var title: String { journalDateText(selected, period == .MONTH ? "MMMM yyyy" : "yyyy", time.timeZone) }
  public var first: Int64 { periodBounds(period: period, nowEpochMillis: snapshot.firstJournalAtEpochMillis() ?? time.now, timeZone: time.timeZone).0 }
  public var canPrevious: Bool { selected > first }
  public var canNext: Bool { selected < periodBounds(period: period, nowEpochMillis: time.now, timeZone: time.timeZone).0 }
  public var shownReading: [JournalReadItem] { saved.showAll ? reading.read : Array(reading.read.prefix(6)) }
  public func update(_ snapshot: JournalSnapshot) {
    let hadReadingPanel = hasReadingPanel
    if self.snapshot != snapshot { derived = nil }
    self.snapshot = snapshot; clampSelection(); dismissMissingItem()
    if hadReadingPanel && !hasReadingPanel { resetExpansion() }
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
  public func groups(hasLists: Bool, wide: Bool = false) -> [JournalGroupLayout] {
    let overview = overview, reading = reading
    var present: Set<JournalSlot> = [.Summary, .ReadingDays]
    if snapshot.booksLoading || !reading.read.isEmpty || !reading.opened.isEmpty { present.insert(.WhatYouRead) }
    if JournalChartData.time(overview) != nil {
      present.insert(.WhenYouRead)
      if period == .YEAR { present.insert(.TimeByMonth) }
    }
    if JournalChartData.pages(overview, timeZone: time.timeZone) != nil { present.insert(.Pages) }
    if !overview.finishedItems.isEmpty { present.insert(.Finished) }
    if !finishedItemsNeedingRating(overview).isEmpty { present.insert(.NeedsRating) }
    if hasLists { present.insert(.Lists) }
    if overview.allRatingsSummary() != nil { present.insert(.Ratings) }
    if overview.showsMostRead && !journalMostReadGroups(overview.topFacets, overview.mediaByItemId()).isEmpty { present.insert(.MostRead) }
    return journalLayout(month: period == .MONTH, wide: wide, present: present)
  }
  public func selectYear(_ year: Bool) {
    guard saved.yearSelected != year else { return }
    saved.yearSelected = year
    // Year disposes the What you read branch even when January shares its start timestamp.
    resetExpansion()
  }
  public func select(_ millis: Int64) {
    let value = periodBounds(period: period, nowEpochMillis: millis, timeZone: time.timeZone).0
    guard value != selected else { return }
    if saved.yearSelected { saved.selectedYear = value } else { saved.selectedMonth = value }
    resetExpansion()
  }
  public func shift(_ amount: Int) {
    guard amount < 0 ? canPrevious : canNext else { return }
    if let date = calendarIn(time.timeZone).date(byAdding: period == .MONTH ? .month : .year, value: amount, to: journalDate(selected)) { select(journalMillis(date)) }
  }
  public func openDay(_ day: JournalActivityDay) { pages = [.day(day)] }
  public func openItem(_ id: String) { pages.append(.item(id)) }
  public func toggleAll() { saved.showAll.toggle() }
  public func toggleOpened() { saved.showOpened.toggle() }
  private func resetExpansion() { saved.showAll = false; saved.showOpened = false }
  private var hasReadingPanel: Bool {
    period == .MONTH && !overview.isEmpty && (snapshot.booksLoading || !reading.read.isEmpty || !reading.opened.isEmpty)
  }
  public func clampSelection() {
    let previous = selected
    let at = snapshot.firstJournalAtEpochMillis() ?? time.now
    saved.selectedMonth = max(saved.selectedMonth, periodBounds(period: .MONTH, nowEpochMillis: at, timeZone: time.timeZone).0)
    saved.selectedYear = max(saved.selectedYear, periodBounds(period: .YEAR, nowEpochMillis: at, timeZone: time.timeZone).0)
    if selected != previous { resetExpansion() }
  }
}

private struct JournalStatsDerivedKey: Equatable {
  let period: JournalPeriod
  let selected: Int64
  let sourceOrder: [SourceType]
  let timeZone: TimeZone
}
private struct JournalStatsDerivedState {
  let hours: [JournalTimeBucket]
  let overview: JournalPeriodOverview
  let reading: JournalWhatYouRead
  let calendar: JournalCalendarData
}
