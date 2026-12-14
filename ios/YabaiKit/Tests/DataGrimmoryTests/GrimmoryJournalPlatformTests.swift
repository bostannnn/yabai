import CoreModel
import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import DataGrimmory

struct GrimmoryJournalPlatformTests {
  @Test func historyConcurrencyIsFourResultsKeepInputOrderAndReportsIncrease() async throws {
    let api = JournalProbeApi()
    let repository = RecordingJournalRepository()
    let reports = Mutex<[[Int]]>([])
    let entries = (1...12).map {
      GrimmoryBookCatalogEntry(
        item: readableItem(remoteId: String($0), format: .EPUB), progress: nil,
        lastReadTime: "2026-04-21T10:00:00Z")
    }
    try await pullGrimmoryJournalCache(
      api: api, accessToken: "token", entries: entries, journalRepository: repository,
      onBookHistoryLoaded: { loaded, total in reports.withLock { $0.append([loaded, total]) } })
    #expect(await api.maximumConcurrent == 4)
    #expect(await api.active == 0)
    #expect(await repository.replacedSessions.map(\.itemId) == entries.map { $0.item.id })
    #expect(reports.withLock { $0 } == (0...12).map { [$0, 12] })
  }
  @Test func unauthorizedAndCancellationAbortPullBeforeReplacingCache() async throws {
    for failure in [ProbeFailure.unauthorized, .cancelled] {
      let api = JournalProbeApi(failure: failure)
      let repository = RecordingJournalRepository()
      let entries = (1...6).map {
        GrimmoryBookCatalogEntry(
          item: readableItem(remoteId: String($0), format: .EPUB), progress: nil,
          lastReadTime: "2026-04-21T10:00:00Z")
      }
      let error = await caughtError {
        try await pullGrimmoryJournalCache(
          api: api, accessToken: "token", entries: entries, journalRepository: repository)
      }
      #expect(
        failure == .unauthorized
          ? error is GrimmoryUnauthorizedException : error is CancellationError)
      #expect(await repository.replacedSourceType == nil)
      #expect(await api.active == 0)
    }
  }
  @Test func enrichmentKeepsCatalogProgressAndPropagatesCancellationAndAuth() async throws {
    let item = readableItem(remoteId: "12", format: .EPUB)
    let entry = GrimmoryBookCatalogEntry(
      item: item, progress: ReadingProgress(itemId: item.id, locatorType: .PERCENT, percent: 0.3),
      isExplicitUnreadReset: true, personalRating: 8, readStatus: "READING",
      lastReadTime: "2026-04-21T10:00:00Z")
    let api = JournalProbeApi()
    let enriched = try await enrichGrimmoryJournalCatalogMetadata(
      api: api, accessToken: "token", entries: [entry])
    #expect(enriched.single().item.bookMetadata?.genres == ["History"])
    #expect(enriched.single().progress == entry.progress)
    #expect(enriched.single().personalRating == entry.personalRating)
    #expect(enriched.single().readStatus == entry.readStatus)
    #expect(enriched.single().lastReadTime == entry.lastReadTime)
    #expect(enriched.single().isExplicitUnreadReset == entry.isExplicitUnreadReset)
    for failure in [ProbeFailure.unauthorized, .cancelled] {
      let error = await caughtError {
        _ = try await enrichGrimmoryJournalCatalogMetadata(
          api: JournalProbeApi(failure: failure), accessToken: "token", entries: [entry])
      }
      #expect(
        failure == .unauthorized
          ? error is GrimmoryUnauthorizedException : error is CancellationError)
    }
  }
  @Test func reviewDeletionAndSessionFailureRetainTheirOwnSyncStates() async throws {
    let item = readableItem(remoteId: "12", format: .EPUB)
    let entry = journalEntry(item: item, rating: nil, reviewText: " ").copy {
      $0.remoteReviewNoteId = "7"
    }
    let repo = RecordingJournalRepository(dirtyEntries: [entry])
    let api = FakeGrimmoryApi()
    #expect(
      try await pushDirtyGrimmoryJournalEntries(
        api: api, accessToken: "token", entries: [item], journalRepository: repo
      ).isEmpty)
    #expect(await api.deletedNoteIds == ["7"])
    #expect(await repo.markedSyncStates[item.id] == .CLEAN)
    #expect(await repo.remoteReviewNoteIds[item.id] == .some(nil))
    let session = journalSession(item: item)
    let failed = RecordingJournalRepository(dirtySessions: [session])
    let errors = try await pushDirtyGrimmoryJournalEntries(
      api: JournalProbeApi(failure: .ordinary), accessToken: "token", entries: [item],
      journalRepository: failed)
    #expect(errors.count == 1)
    #expect(await failed.markedSessionSyncStates[session.id] == .FAILED)
    for failure in [ProbeFailure.unauthorized, .cancelled, .retryable] {
      let repository = RecordingJournalRepository(dirtySessions: [session])
      let error = await caughtError {
        _ = try await pushDirtyGrimmoryJournalEntries(
          api: JournalProbeApi(failure: failure), accessToken: "token", entries: [item],
          journalRepository: repository)
      }
      #expect(error != nil)
      #expect(await repository.markedSessionSyncStates.isEmpty)
    }
  }
  @Test func remotePusherFiltersSourcesAndForwardsFlags() async throws {
    let client = SessionClientProbe()
    let repository = RecordingJournalRepository()
    let pusher = GrimmoryRemoteJournalPusher(sessionClient: client, journalRepository: repository)
    let book = readableItem(remoteId: "12")
    #expect(
      try await pusher.pushPendingJournalEntries(items: [
        readableItem(sourceType: .KAVITA, remoteId: "1")
      ]).isEmpty)
    #expect(
      try await pusher.pushPendingJournalEntries(
        items: [book], pushJournalEntries: false, pushReadingSessions: false
      ).isEmpty)
    #expect(await client.calls == 0)
    #expect(
      try await pusher.pushPendingJournalEntries(
        items: [readableItem(sourceType: .KAVITA, remoteId: "1"), book], pushJournalEntries: false,
        pushReadingSessions: true
      ).count == 1)
    #expect(await client.items == [book])
    #expect(await client.flags == [false, true])
  }
}
private enum ProbeFailure: Sendable { case unauthorized, cancelled, ordinary, retryable }
private actor JournalProbeApi: GrimmoryApi {
  let failure: ProbeFailure?
  var active = 0, maximumConcurrent = 0
  init(failure: ProbeFailure? = nil) { self.failure = failure }
  func failIfNeeded() throws {
    switch failure {
    case .unauthorized: throw GrimmoryUnauthorizedException()
    case .cancelled: throw CancellationError()
    case .ordinary: throw GrimmoryError("Refused")
    case .retryable: throw URLError(.cannotConnectToHost)
    case nil: break
    }
  }
  func login(username: String, password: String) async throws -> GrimmorySession {
    throw GrimmoryError("Unused")
  }
  func getLibraries(accessToken: String) async throws -> [Library] { [] }
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] { [] }
  nonisolated func bookContentUrl(bookId: String, bookType: String?) -> String { "" }
  nonisolated func bookCoverUrl(bookId: String) -> String { "" }
  func getNotebookEntriesExport(accessToken: String, types: [String], search: String?, sort: String)
    async throws -> [GrimmoryNotebookEntryDto]
  { [] }
  func getReadingSessionsForBook(accessToken: String, bookId: String, pageSize: Int) async throws
    -> [GrimmoryReadingSessionDto]
  {
    active += 1
    maximumConcurrent = max(active, maximumConcurrent)
    defer { active -= 1 }
    try failIfNeeded()
    // Force overlap and varying completion order without shared mutable test state.
    try await Task.sleep(for: .milliseconds(5 * (5 - (Int(bookId) ?? 0) % 4)))
    return [
      GrimmoryReadingSessionDto(
        id: Int64(bookId), startTime: "2026-04-21T10:00:00Z", endTime: "2026-04-21T10:01:00Z")
    ]
  }
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry? {
    try failIfNeeded()
    return GrimmoryBookCatalogEntry(
      item: readableItem(remoteId: bookId, format: .EPUB).copy {
        $0.bookMetadata = BookMetadata(genres: ["History"])
      }, progress: nil, personalRating: 1)
  }
  func createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest)
    async throws
  { try failIfNeeded() }
}
private actor SessionClientProbe: GrimmoryJournalSessionClient {
  var calls = 0, items: [ReadableItem] = [], flags: [Bool] = []
  func pushDirtyJournalEntries(
    items: [ReadableItem], journalRepository: any JournalRepository, pushJournalEntries: Bool,
    pushReadingSessions: Bool
  ) async throws -> [any Error] {
    calls += 1
    self.items = items
    flags = [pushJournalEntries, pushReadingSessions]
    return [GrimmoryError("Recorded")]
  }
}
