import CoreModel
import DataRepository
import Testing

struct ApplyReadStatusChangeUseCaseTest {
  @Test("mark as read updates local progress as dirty for coordinator flush")
  func markAsReadUpdatesLocalProgressAsDirtyForCoordinatorFlush() async throws {
    let store = TestProgressSyncStore()
    let journal = RecordingJournal()
    let result = try await ApplyReadStatusChangeUseCase(
      progressSyncStore: store, journalRepository: journal)(item: grimmoryBook(), markAsRead: true)
    let snapshot = try #require(store.getProgress(item: grimmoryBook()))
    #expect(result.applied)
    #expect(snapshot.isFinished)
    #expect(abs((snapshot.percent ?? -1) - 1) <= 0.0001)
    #expect(snapshot.syncState == .DIRTY)
    #expect(journal.state.value.recorded.count == 1)
    #expect(journal.state.value.recorded.first?.item.id == grimmoryBook().id)
    #expect(journal.state.value.recorded.first?.isFinished == true)
  }
  @Test("mark as unread leaves local unread reset dirty for coordinator flush")
  func markAsUnreadLeavesLocalUnreadResetDirtyForCoordinatorFlush() async throws {
    let store = TestProgressSyncStore()
    let journal = RecordingJournal()
    store.saveProgress(
      item: grimmoryBook(), locator: ProgressSyncLocator(locatorType: .PERCENT, percent: 1),
      isFinished: true)
    let result = try await ApplyReadStatusChangeUseCase(
      progressSyncStore: store, journalRepository: journal)(item: grimmoryBook(), markAsRead: false)
    let snapshot = try #require(store.getProgress(item: grimmoryBook()))
    #expect(result.applied)
    #expect(!snapshot.isFinished)
    #expect(snapshot.isExplicitUnreadReset)
    #expect(abs(snapshot.percent ?? -1) <= 0.0001)
    #expect(snapshot.syncState == .DIRTY)
    #expect(journal.state.value.takenBack.count == 1)
    let takenBack = try #require(journal.state.value.takenBack.first)
    #expect(takenBack.itemId == grimmoryBook().id)
    let expectedRange: ClosedRange<Int64> = (23 * 60 * 60 * 1000)...(25 * 60 * 60 * 1000)
    #expect(expectedRange.contains(currentEpochMillis() - takenBack.since))
  }
  @Test("mark as unread clears persisted local comic reader position immediately")
  func markAsUnreadClearsPersistedLocalComicReaderPositionImmediately() async throws {
    let item = ReadableItem(
      id: "kavita:item:7", sourceType: .KAVITA, libraryId: "kavita:library:4", remoteId: "7",
      title: "One Piece", format: .CBZ)
    let store = TestProgressSyncStore(preferences: [
      item.id: [
        "resumeAnchorPage": "17", "resumeSegment": "Full",
        "resumeScrollOffsetRatio": "0.6", "readerMode": "VerticalScroll",
      ]
    ])
    let result = try await ApplyReadStatusChangeUseCase(progressSyncStore: store)(
      item: item, markAsRead: false)
    let snapshot = try #require(store.getProgress(item: item))
    #expect(result.applied)
    #expect(snapshot.isExplicitUnreadReset)
    #expect(store.state.value.preferences[item.id] == ["readerMode": "VerticalScroll"])
  }
  @Test("mark as unread keeps unread reset dirty for retry")
  func markAsUnreadKeepsUnreadResetDirtyForRetry() async throws {
    let store = TestProgressSyncStore()
    let item = grimmoryBook()
    store.saveProgress(
      item: item, locator: ProgressSyncLocator(locatorType: .PERCENT, percent: 1), isFinished: true,
      updatedAtEpochMillis: 77)
    let result = try await ApplyReadStatusChangeUseCase(progressSyncStore: store)(
      item: item, markAsRead: false)
    let snapshot = try #require(store.getProgress(item: item))
    #expect(result.applied)
    #expect(!snapshot.isFinished)
    #expect(snapshot.isExplicitUnreadReset)
    #expect(abs(snapshot.percent ?? -1) <= 0.0001)
    #expect(snapshot.syncState == .DIRTY)
  }
}
private func grimmoryBook() -> ReadableItem {
  ReadableItem(
    id: "grimmory:item:7", sourceType: .GRIMMORY, libraryId: "grimmory:library:4", remoteId: "7",
    title: "Dune", format: .EPUB)
}
