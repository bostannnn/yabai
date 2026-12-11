import CoreModel
import Testing

@testable import FeatureJournal

struct JournalSourceOrderTest {
  private let now: Int64 = 1_800_000_000_000
  private let order: [SourceType] = [.LOCAL, .GRIMMORY, .STUMP, .KAVITA]
  private var events: [JournalReadingEvent] {
    SourceType.allCases.map { source in
      JournalReadingEvent(
        id: source.rawValue, itemId: source.rawValue, sourceType: source, libraryId: "library",
        itemTitle: source.rawValue, coverUrl: nil, itemKind: .BOOK, format: .EPUB,
        eventType: .STARTED, fromPercent: nil, toPercent: 0, fromPage: nil, toPage: nil,
        pageCount: nil, occurredAtEpochMillis: now)
    }
  }
  @Test("snapshot month and year source counts follow the rail and preserve every statistic")
  func snapshotOrder() {
    let computer = JournalStateComputer(nowEpochMillis: { now })
    let original = computer.snapshot(events: events, entries: [])
    let reordered = computer.snapshot(events: events, entries: [], sourceOrder: order)
    #expect(reordered.monthStats.sourceCounts.keys == order)
    #expect(reordered.yearStats.sourceCounts.keys == order)
    #expect(reordered.monthStats.sourceCounts == ModelOrderedMap(order.map { ($0, 1) }))
    #expect(original == reordered)
  }
  @Test("displayed period uses the live rail order even when the stored snapshot used the default")
  func liveOrder() {
    let snapshot = JournalStateComputer(nowEpochMillis: { now }).snapshot(
      events: events, entries: [])
    for period in JournalPeriod.allCases {
      let original = computePeriodOverview(
        snapshot: snapshot, period: period, referenceEpochMillis: now)
      let reordered = computePeriodOverview(
        snapshot: snapshot, period: period, referenceEpochMillis: now, sourceOrder: order)
      #expect(original.stats.sourceCounts.keys == SourceType.allCases)
      #expect(reordered.stats.sourceCounts.keys == order)
      #expect(original == reordered)
    }
  }
  @Test("sources absent from the rail preference are appended without inventing counts")
  func missingSources() {
    let snapshot = JournalStateComputer(nowEpochMillis: { now }).snapshot(
      events: events.filter { $0.sourceType != .LOCAL }, entries: [], sourceOrder: [.GRIMMORY])
    #expect(snapshot.monthStats.sourceCounts.keys == [.GRIMMORY, .KAVITA, .STUMP])
    #expect(computeStats(events: []).withSourceOrder(order).sourceCounts.isEmpty)
  }
}
