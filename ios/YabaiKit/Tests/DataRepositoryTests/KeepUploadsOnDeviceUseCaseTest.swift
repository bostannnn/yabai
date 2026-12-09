import CoreModel
import DataRepository
import Testing

struct KeepUploadsOnDeviceUseCaseTest {
  @Test("keeping a gone book's uploads stops them and keeps everything")
  func keepingAGoneBooksUploadsStopsThemAndKeepsEverything() async throws {
    let gone = "grimmory:item:2"
    let other = "grimmory:item:3"
    let store = TestProgressSyncStore(initial: [progress(gone, .FAILED), progress(other, .DIRTY)])
    let journal = RecordingJournal(
      entries: [entry(gone), entry(other)],
      sessions: [session("local:gone:1", gone), session("local:other:1", other)])
    try await KeepUploadsOnDeviceUseCase(progressSyncStore: store, journalRepository: journal)(
      itemIds: [gone])
    #expect(store.currentProgressByItemId()[gone]?.syncState == .CLEAN)
    #expect(store.currentProgressByItemId()[gone]?.percent == 0.4)
    #expect(store.currentProgressByItemId()[other]?.syncState == .DIRTY)
    #expect(journal.state.value.entryStates == [gone: .LOCAL_ONLY])
    #expect(journal.state.value.sessionStates == ["local:gone:1": .LOCAL_ONLY])
  }
}
func progress(_ id: String, _ state: SyncState) -> ProgressSyncSnapshot {
  ProgressSyncSnapshot(
    itemId: id, locatorType: .PERCENT, percent: 0.4, syncState: state, updatedAtEpochMillis: 1000)
}
func entry(_ id: String) -> ItemJournalEntry {
  ItemJournalEntry(
    itemId: id, sourceType: .GRIMMORY, libraryId: "grimmory:library:1", itemTitle: id,
    coverUrl: nil, itemKind: .BOOK, format: .EPUB, rating: 4, reviewText: "",
    reviewedAtEpochMillis: nil,
    updatedAtEpochMillis: 300, syncState: .DIRTY)
}
func session(_ id: String, _ itemId: String) -> JournalReadingSession {
  JournalReadingSession(
    id: id, itemId: itemId, sourceType: .GRIMMORY, libraryId: "grimmory:library:1",
    itemTitle: itemId,
    coverUrl: nil, itemKind: .BOOK, format: .EPUB, mediaType: .BOOK,
    startedAtEpochMillis: 100, endedAtEpochMillis: 200, durationMillis: 100,
    fromPercent: nil, toPercent: nil, fromPage: nil, toPage: nil, pageCount: nil, syncState: .DIRTY)
}
