import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Testing

@testable import AppCore

@MainActor struct AppPendingRemoteSyncTest {
  private let inLibrary = ReadableItem(
    id: "grimmory:item:1", sourceType: .GRIMMORY, libraryId: "grimmory:library:1",
    remoteId: "1", title: "Still here", format: .EPUB)
  private let gone = "grimmory:item:2"

  @Test("uploads for a book gone from a loaded library leave the queue for the gone list")
  func uploadsForABookGoneFromALoadedLibraryLeaveTheQueueForTheGoneList() throws {
    let summary = buildPendingRemoteSyncSummary(
      progressByItemId: [inLibrary.id: progress(inLibrary.id), gone: progress(gone)],
      journalSnapshot: .init(sessions: [session(1), session(2)], entries: [entry()]),
      catalogItems: [inLibrary], reachabilityBySource: [:], attemptsBySource: [:],
      isCatalogComplete: true)
    #expect(summary.totalCount == 1)
    let group = try persistenceSingle(summary.groups)
    #expect(group.items.map(\.itemId) == [inLibrary.id])
    #expect(summary.goneItemIds == [gone])
    let artifacts = RemoteSyncArtifact.allCases.flatMap { kind in
      summary.goneItems.filter { $0.artifact == kind }.map(\.artifact)
    }
    #expect(artifacts == [.PROGRESS, .JOURNAL_ENTRY, .READING_SESSION, .READING_SESSION])
    #expect(summary.goneItems.allSatisfy {
      $0.itemTitle == "Moths of Lisbon" && $0.sourceType == .GRIMMORY
    })
  }

  @Test("nothing is gone while the library is still loading")
  func nothingIsGoneWhileTheLibraryIsStillLoading() throws {
    let summary = buildPendingRemoteSyncSummary(
      progressByItemId: [gone: progress(gone)], journalSnapshot: .init(sessions: [session(1)]),
      catalogItems: [inLibrary], reachabilityBySource: [:], attemptsBySource: [:],
      isCatalogComplete: false)
    #expect(summary.goneItems.isEmpty)
    let group = try persistenceSingle(summary.groups)
    #expect(group.items.map(\.artifact) == [.READING_SESSION])
  }

  @Test("a server the app holds no books from proves nothing gone")
  func aServerTheAppHoldsNoBooksFromProvesNothingGone() throws {
    let other = inLibrary.copy { $0.id = "kavita:item:9"; $0.sourceType = .KAVITA }
    let summary = buildPendingRemoteSyncSummary(
      progressByItemId: [gone: progress(gone)], journalSnapshot: .init(sessions: [session(1)]),
      catalogItems: [other], reachabilityBySource: [:], attemptsBySource: [:], isCatalogComplete: true)
    #expect(summary.goneItems.isEmpty)
    #expect(summary.totalCount == 1)
  }

  @Test("kept uploads are neither waiting nor gone")
  func keptUploadsAreNeitherWaitingNorGone() throws {
    let summary = buildPendingRemoteSyncSummary(
      progressByItemId: [gone: progress(gone, .CLEAN)],
      journalSnapshot: .init(sessions: [session(1, .LOCAL_ONLY)], entries: [entry(.LOCAL_ONLY)]),
      catalogItems: [inLibrary], reachabilityBySource: [:], attemptsBySource: [:],
      isCatalogComplete: true)
    #expect(summary.goneItems.isEmpty)
    #expect(summary.totalCount == 0)
  }

  private func progress(_ id: String, _ state: SyncState = .DIRTY) -> ReaderProgressSnapshot {
    .init(itemId: id, locatorType: .PERCENT, percent: 0.4, syncState: state, updatedAtEpochMillis: 1_000)
  }

  private func session(_ id: Int, _ state: SyncState = .DIRTY) -> JournalReadingSession {
    .init(
      id: "local:gone:\(id)", itemId: gone, sourceType: .GRIMMORY, libraryId: "grimmory:library:1",
      itemTitle: "Moths of Lisbon", coverUrl: nil, itemKind: .BOOK, format: .EPUB, mediaType: .BOOK,
      startedAtEpochMillis: 100, endedAtEpochMillis: 200, durationMillis: 100,
      fromPercent: nil, toPercent: nil, fromPage: nil, toPage: nil, pageCount: nil, syncState: state)
  }

  private func entry(_ state: SyncState = .DIRTY) -> ItemJournalEntry {
    .init(
      itemId: gone, sourceType: .GRIMMORY, libraryId: "grimmory:library:1", itemTitle: "Moths of Lisbon",
      coverUrl: nil, itemKind: .BOOK, format: .EPUB, rating: 4, reviewText: "",
      reviewedAtEpochMillis: nil, updatedAtEpochMillis: 300, syncState: state)
  }
}
