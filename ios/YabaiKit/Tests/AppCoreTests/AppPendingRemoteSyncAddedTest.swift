import AppCore
import CoreModel
import DataRepository
import Testing

struct AppPendingRemoteSyncAddedTest {
  private func upload(
    _ id: String, _ state: AppPendingRemoteSyncItemState, source: SourceType = .KAVITA
  ) -> AppPendingRemoteSyncItem {
    AppPendingRemoteSyncItem(
      artifact: .PROGRESS, artifactInstanceId: "instance", itemId: id, itemTitle: "Title",
      sourceType: source, state: state, updatedAtEpochMillis: nil)
  }

  @Test func addedSortKeyUsesRawNamesUnescapedFieldsAndZeroForMissingTime() {
    // AppPendingRemoteSync.kt joins seven fields with ":" and excludes the subtitle.
    let queued = upload("id", .QUEUED)
    #expect(queued.sortKey == "KAVITA:QUEUED:PROGRESS:Title:id:instance:0")
    let failed = AppPendingRemoteSyncItem(
      artifact: .READING_SESSION, artifactInstanceId: "session:5", itemId: "item:7",
      itemTitle: "A: B", itemSubtitle: "Ignored", sourceType: .GRIMMORY,
      state: .FAILED, updatedAtEpochMillis: 1_798_000_123_456)
    #expect(failed.sortKey == "GRIMMORY:FAILED:READING_SESSION:A: B:item:7:session:5:1798000123456")
  }

  @Test func addedCountsSumOnlyGroups() {
    // AppPendingRemoteSync.kt counts uploads per state within groups, excluding goneItems.
    let first = AppPendingRemoteSyncSourceGroup(
      sourceType: .KAVITA, connectivityState: .Offline,
      items: [upload("1", .QUEUED), upload("2", .FAILED), upload("3", .QUEUED)])
    let second = AppPendingRemoteSyncSourceGroup(
      sourceType: .GRIMMORY, connectivityState: .Online,
      items: [upload("4", .FAILED, source: .GRIMMORY)],
      lastAttempt: .init(attemptedAtEpochMillis: 50))
    #expect(first.queuedCount == 2)
    #expect(first.failedCount == 1)
    #expect(first.totalCount == 3)
    let summary = AppPendingRemoteSyncSummary(groups: [first, second], goneItems: [upload("5", .FAILED)])
    #expect(summary.queuedCount == 2)
    #expect(summary.failedCount == 2)
    #expect(summary.totalCount == 4)
    #expect(summary.hasPending)
  }

  @Test func addedGoneOnlyIsNotPendingAndUsesFirstOccurrenceOrder() {
    // AppPendingRemoteSync.kt goneItemIds uses linkedSetOf with Kotlin string identity.
    let ids = ["z", "a", "z", "é", "e\u{301}", "a"]
    let summary = AppPendingRemoteSyncSummary(goneItems: ids.map { upload($0, .QUEUED) })
    #expect(summary.goneItemIds.map(textKey) == ["z", "a", "é", "e\u{301}"].map(textKey))
    #expect(summary.totalCount == 0)
    #expect(summary.queuedCount == 0)
    #expect(summary.failedCount == 0)
    #expect(!summary.hasPending)
    #expect(AppPendingRemoteSyncSummary().goneItemIds.isEmpty)
  }
}
