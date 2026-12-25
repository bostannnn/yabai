import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SyncSettingsProjectionTest {
  @Test func labelsCountsDatesAndRemovedBookOrder() throws {
    let rows: [SyncRow] = [
      ("1", "Two", "Subtitle", .KAVITA, .session, false, 86_400_000),
      ("2", "one", nil, .KAVITA, .entry, true, 0),
      ("3", "ONE", nil, .GRIMMORY, .progress, false, nil),
    ]
    let groups: [SyncGroup] = [
      (.KAVITA, .Offline, Array(rows.prefix(2)), 100, "timeout"),
      (.GRIMMORY, .Checking, Array(rows.suffix(1)), 86_400_000, nil),
    ]
    let value = toSyncSettingsUiState(
      groups: groups, goneItems: rows,
      sourceOrder: [.GRIMMORY, .KAVITA], now: 86_400_000, zone: .gmt,
      locale: Locale(identifier: "en_US"))
    #expect(value.pendingCount == 3 && value.queuedCount == 2 && value.failedCount == 1)
    #expect(value.waitingSinceLabel == "1 Jan")
    #expect(value.lastAttemptLabel == "today at 00:00")
    #expect(value.goneItems.map(\.bookKey) == ["3", "2", "1"])
    #expect(
      value.goneItems.map(\.artifactLabel) == ["Progress", "Journal entry", "Reading session"])
    #expect(value.sourceGroups.map(\.stateLabel) == ["Checking", "Needs retry"])
    let group = try #require(value.sourceGroups.last)
    #expect(group.lastError == "timeout")
    #expect(group.lastAttemptLabel?.hasPrefix("Last attempt: 1/1/70") == true)
    #expect(group.items.map(\.stateLabel) == ["Queued", "Failed"])
    #expect(group.items.map(\.updatedAtLabel) == ["since 2 Jan", "since 1 Jan"])
    #expect(group.items.first?.subtitle == "Subtitle")
    #expect(group.sourceType == .KAVITA && group.items.map(\.itemId) == ["1", "2"])
    #expect(group.queueRows().map(\.itemId) == ["1", "2"])
  }

  @Test func allConnectivityStatesAndNoTimes() {
    for (state, label) in [
      (SourceConnectivityState.Offline, "Offline"), (.Online, "Online"),
      (.Unknown, "Queued"), (.Checking, "Checking"),
    ] {
      let value = toSyncSettingsUiState(
        groups: [(.KAVITA, state, [], nil, nil)], goneItems: [],
        sourceOrder: [], now: 0, zone: .gmt, locale: Locale(identifier: "en_US"))
      #expect(value.sourceGroups.first?.stateLabel == label)
      #expect(value.lastAttemptLabel == nil && value.waitingSinceLabel == nil)
    }
  }
}
