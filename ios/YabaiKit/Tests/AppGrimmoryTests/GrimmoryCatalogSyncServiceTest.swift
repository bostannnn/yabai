import AppCore
import CoreDatabase
import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore
import FeatureSettings
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

struct GrimmoryCatalogSyncServiceTest {
  private func storedSync(
    _ api: FakeGrimmoryApi, store: FakeGrimmoryCredentialStore, refresh: Bool = false
  ) async throws -> SourceSyncExecutionResult {
    let subject = AppGrimmoryCoordinator(
      grimmoryCatalogSyncer: service(api, reader: reader, journal: journal),
      grimmoryCredentialStore: store, remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy())
    let input = RemoteSourceConnectionUiState(
      source: .GRIMMORY, displayName: "Grimmory", baseUrl: "https://grimmory.example",
      username: "reader", password: "")
    guard case .ready(let request, let state, let session, let success, let failure) =
      subject.prepareRefresh(connection: input) else { throw GrimmoryError("Expected saved session") }
    return try await subject.executeSync(
      preparation: .init(request: request, activeConnection: state, fallbackSession: session,
                         successConnectionMessage: success, failurePrefix: failure),
      clearCoverState: {}, refresh: refresh)
  }

  @Test(arguments: [false, true])
  func syncDoesNotOverwriteLaterSignIn(renew: Bool) async throws {
    let store = FakeGrimmoryCredentialStore(savedGrimmorySession().copy {
      if renew { $0.accessToken = "expired-access-token" }
    })
    let replacement = savedGrimmorySession().copy {
      if renew { $0.baseUrl = "https://other.example" } else { $0.username = "other" }
    }
    let api = FakeGrimmoryApi(readBooks(1), unauthorized: .libraries) { _ in
      try await store.save(session: replacement)
      return []
    }
    guard case .success = try await storedSync(api, store: store) else {
      Issue.record("Expected success"); return
    }
    #expect(api.calls.histories.count == 1)
    #expect(store.sessionFlow.value == replacement)
  }

  @Test(arguments: ["catalog", "progress", "journal"])
  func cancelledSyncRetainsRenewal(stage: String) async throws {
    let store = FakeGrimmoryCredentialStore(savedGrimmorySession().copy {
      $0.accessToken = "expired-access-token"
    })
    let api: FakeGrimmoryApi
    switch stage {
    case "catalog":
      api = FakeGrimmoryApi([], unauthorized: .libraries, listFailure: CancellationError())
    case "progress":
      api = FakeGrimmoryApi([.init(item: queuedPDF(), progress: nil)],
                            unauthorized: .progress, progressFailure: CancellationError())
    default:
      api = FakeGrimmoryApi(readBooks(1), unauthorized: .notebook) { _ in throw CancellationError() }
    }
    await #expect(throws: CancellationError.self) {
      try await storedSync(api, store: store, refresh: stage == "catalog")
    }
    #expect(api.calls.refreshes.count == 1)
    #expect(store.sessionFlow.value?.accessToken == "fresh-access-token")
    #expect(store.sessionFlow.value?.refreshToken == "fresh-refresh-token")
  }

  private let writer = RecordingRemoteCatalogWriter()
  private let reader = GrimmoryTestReaderSessionStore()
  private let journal = GrimmoryRecordingJournalRepository()
  private let login = GrimmoryCatalogSyncRequest(
    displayName: "Grimmory", baseUrl: "https://grimmory.example/",
    username: "user", password: "password")
  private let saved = GrimmoryCatalogSyncRequest(
    displayName: "Grimmory", baseUrl: "https://grimmory.example/",
    username: "user", accessToken: "saved-access-token")
  private var expired: GrimmoryCatalogSyncRequest {
    saved.copy {
      $0.accessToken = "expired-access-token"
      $0.refreshToken = "saved-refresh-token"
    }
  }

  private func service(
    _ api: FakeGrimmoryApi, reader: GrimmoryTestReaderSessionStore? = nil,
    journal: GrimmoryRecordingJournalRepository? = nil, backup: FakeGrimmoryApi? = nil,
    now: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) -> GrimmoryCatalogSyncService {
    GrimmoryCatalogSyncService(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { address in
        if address == "https://backup.example/", let backup { return backup }
        return api
      }, remoteCatalogWriter: writer, readerSessionStore: reader, journalRepository: journal,
      nowEpochMillis: now)
  }

  @Test("connect validates Grimmory access without writing the catalog")
  func connectValidatesGrimmoryAccessWithoutWritingTheCatalog() async throws {
    let api = FakeGrimmoryApi([.init(item: book("book-1"), progress: nil)])
    let result = try await service(api).connect(request: login)
    #expect(api.calls.lastLogin == ["user", "password"])
    #expect(result.libraryCount == 1)
    #expect(result.session?.accessToken == "access-token")
    #expect(result.session?.refreshToken == "refresh-token")
    #expect(api.calls.libraries == ["access-token"])
    #expect(writer.state.libraries.isEmpty)
    #expect(writer.state.items.isEmpty)
    #expect(writer.state.replacedSourceType == nil)
  }

  @Test("sync fetches grimmory catalog and writes remote room entities")
  func syncFetchesGrimmoryCatalogAndWritesRemoteRoomEntities() async throws {
    let api = FakeGrimmoryApi([.init(item: book("book-1"), progress: nil)])
    let result = try await service(api, now: { 1_775_046_600_000 }).sync(request: login)
    #expect(api.calls.lastLogin == ["user", "password"])
    #expect(result.libraryCount == 1)
    #expect(result.itemCount == 1)
    #expect(result.supportedFormatCounts == [.EPUB: 1])
    #expect(result.session?.accessToken == "access-token")
    #expect(result.session?.refreshToken == "refresh-token")
    #expect(writer.state.replacedSourceType == .GRIMMORY)
    #expect(writer.state.libraries.map(\.id) == [SourceType.GRIMMORY.remoteLibraryId("g-books")])
    #expect(writer.state.items.map(\.id) == [SourceType.GRIMMORY.remoteItemId("book-1")])
    #expect(try single(writer.state.items).updatedAtEpochMillis == 1_775_046_600_000)
  }

  @Test("sync enriches grimmory journal books with detail genres before writing catalog")
  func syncEnrichesGrimmoryJournalBooksWithDetailGenresBeforeWritingCatalog() async throws {
    let list = book("book-1", title: "Book without list genres")
    let detail = list.copy {
      $0.bookMetadata = BookMetadata(authors: ["Ada Author"], genres: ["Classics", "Fiction"])
    }
    let api = FakeGrimmoryApi(
      [.init(item: list, progress: nil, personalRating: 8, lastReadTime: "2026-04-21T10:00:00Z")],
      details: ["book-1": .init(item: detail, progress: nil)])
    try await service(api).sync(request: login)
    #expect(api.calls.detail == ["access-token:book-1"])
    #expect(try single(writer.state.items).bookGenresJson == "Classics\u{1F}Fiction")
  }

  @Test("sync with nothing new on the server writes nothing and keeps the covers")
  func syncWithNothingNewOnTheServerWritesNothingAndKeepsTheCovers() async throws {
    let item = book("book-1")
    writer.store(item)
    let result = try await service(FakeGrimmoryApi([.init(item: item, progress: nil)])).sync(
      request: login)
    #expect(!result.hasCatalogChanges)
    #expect(writer.state.replaceCalls == 0)
    #expect(writer.state.deltas.isEmpty)
    #expect(result.itemCount == 1)
  }

  private func queuedPDF(file: String? = nil, title: String = "Book") -> ReadableItem {
    let item = book("42", format: .PDF, file: file, pages: 120, title: title)
    reader.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: 9, percent: 0.4),
      syncState: .DIRTY, pageCount: item.pageCount)
    return item
  }

  @Test(
    "sync keeps the saved catalog and reports the upload when the server stops answering after the save"
  )
  func syncKeepsTheSavedCatalogAndReportsTheUploadWhenTheServerStopsAnsweringAfterTheSave()
    async throws
  {
    let item = queuedPDF()
    let api = FakeGrimmoryApi(
      [.init(item: item, progress: nil)], progressFailure: URLError(.cannotConnectToHost))
    let result = try await service(api, reader: reader).sync(request: login)
    #expect(writer.state.items.map(\.id) == [item.id])
    let failure = try single(result.progressPushFailures)
    #expect((failure as? URLError)?.code == .cannotConnectToHost)
    #expect(result.session?.accessToken == "access-token")
    #expect(reader.getProgress(item: item)?.syncState == .DIRTY)
    #expect(api.calls.books.count == 1)
  }

  @Test(
    "an upload the main address drops is retried on the backup without fetching the catalog again")
  func anUploadTheMainAddressDropsIsRetriedOnTheBackupWithoutFetchingTheCatalogAgain() async throws
  {
    let item = queuedPDF()
    let entries = [GrimmoryBookCatalogEntry(item: item, progress: nil)]
    let home = FakeGrimmoryApi(entries, progressFailure: URLError(.cannotConnectToHost))
    let backup = FakeGrimmoryApi(entries)
    let request = login.copy { $0.backupBaseUrl = "https://backup.example/" }
    let result = try await service(home, reader: reader, backup: backup).sync(request: request)
    #expect(result.progressPushFailures.isEmpty)
    #expect(result.activeBaseUrl == "https://backup.example/")
    #expect(try single(backup.calls.updates).bookId == "42")
    #expect(backup.calls.books.isEmpty)
    #expect(writer.state.replaceCalls == 1)
    #expect(reader.getProgress(item: item)?.syncState == .CLEAN)
  }

  @Test("refresh loads reading history only for a book read on the server since the last sync")
  func refreshLoadsReadingHistoryOnlyForABookReadOnTheServerSinceTheLastSync() async throws {
    let read = GrimmoryBookCatalogEntry(
      item: book("book-1"), progress: nil, lastReadTime: "2026-10-30T20:00:00Z")
    let other = GrimmoryBookCatalogEntry(
      item: book("book-2"), progress: nil, lastReadTime: "2026-10-29T20:00:00Z")
    try await service(FakeGrimmoryApi([read, other]), journal: journal).sync(request: login)
    let api = FakeGrimmoryApi([read.copy { $0.lastReadTime = "2026-11-01T09:00:00Z" }, other])
    let refresh = GrimmoryCatalogSyncService(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      remoteCatalogWriter: RecordingRemoteCatalogWriter(), journalRepository: journal)
    try await refresh.refresh(request: login)
    #expect(api.calls.histories == ["book-1"])
    #expect(journal.replaceCount == 2)
  }

  @Test("refresh after a sync with nothing new writes nothing and loads no journal history")
  func refreshAfterASyncWithNothingNewWritesNothingAndLoadsNoJournalHistory() async throws {
    let item = book("book-1")
    let detail = item.copy { $0.bookMetadata = BookMetadata(genres: ["Classics"]) }
    let api = FakeGrimmoryApi(
      [
        .init(item: item, progress: nil, personalRating: 8),
        .init(item: book("book-2"), progress: nil),
      ],
      details: ["book-1": .init(item: detail, progress: nil)])
    let subject = service(api, journal: journal, now: { 1000 })
    try await subject.sync(request: login)
    writer.rememberCatalog()
    let count = api.calls.notebooks.count
    let result = try await subject.refresh(request: login)
    #expect(!result.hasCatalogChanges)
    #expect(writer.state.replaceCalls == 1)
    #expect(writer.state.deltas.isEmpty)
    #expect(result.itemCount == 2)
    #expect(api.calls.notebooks.count == count)
    #expect(journal.replaceCount == 1)
  }

  @Test("refresh writes only the book added on the server")
  func refreshWritesOnlyTheBookAddedOnTheServer() async throws {
    let first = book("book-1")
    let added = book("book-2", title: "New book")
    writer.store(first)
    let api = FakeGrimmoryApi([
      .init(item: first, progress: nil), .init(item: added, progress: nil),
    ])
    let result = try await service(api).refresh(request: login)
    #expect(result.hasCatalogChanges)
    #expect(writer.state.replaceCalls == 0)
    let delta = try single(writer.state.deltas)
    #expect(delta.upsertItems.map(\.id) == [added.id])
  }

  @Test("sync reports grimmory journal push failures")
  func syncReportsGrimmoryJournalPushFailures() async throws {
    let item = book("book-1")
    let api = FakeGrimmoryApi([.init(item: item, progress: nil)])
    let repository = GrimmoryRecordingJournalRepository(dirtyEntries: [
      journalEntry(item, rating: 8)
    ])
    let result = try await service(api, journal: repository).sync(request: login)
    #expect(result.progressPushFailures.count == 1)
    #expect(
      try single(result.progressPushFailures).localizedDescription
        == "Updating Grimmory rating is not implemented.")
  }

  @Test("sync's bar moves until the book list is in, then fills by the counted work")
  func syncsBarMovesUntilTheBookListIsInThenFillsByTheCountedWork() async throws {
    let api = FakeGrimmoryApi(readBooks(3))
    var steps: [GrimmorySyncProgress] = []
    _ = try await service(api, journal: journal).sync(request: saved) { steps.append($0) }
    #expect(
      Array(ModelStringSet(steps.map(\.message))) == [
        "Connecting", "Getting the book list", "Saving the library", "Uploading reading progress",
        "Reading history", "Reading history · 0 of 3 books", "Reading history · 1 of 3 books",
        "Reading history · 2 of 3 books", "Reading history · 3 of 3 books",
        "Uploading journal changes",
      ])
    let fractions = steps.map(\.fraction)
    let first = try #require(fractions.firstIndex { $0 != nil })
    #expect(Array(fractions.prefix(first)) == [nil, nil])
    let counted = try fractions.dropFirst(first).map { try #require($0) }
    #expect(counted == counted.sorted())
    let last = try #require(counted.last)
    #expect(last < 1)
  }

  @MainActor
  @Test(
    "sync works off the caller's thread and hands it every step there, in order, before returning")
  func syncWorksOffTheCallersThreadAndHandsItEveryStepThereInOrderBeforeReturning() async throws {
    let api = FakeGrimmoryApi(readBooks(1))
    var steps: [String] = []
    _ = try await service(api, journal: journal).sync(request: saved) { step in
      MainActor.assertIsolated()
      #expect(Thread.isMainThread)
      steps.append(step.message)
    }
    #expect(api.calls.bookListOnMain == false)
    #expect(!steps.isEmpty)
    #expect(steps.last == "Uploading journal changes")
  }

  @Test("reading history counts one book without a plural and large counts with separators")
  func readingHistoryCountsOneBookWithoutAPluralAndLargeCountsWithSeparators() {
    #expect(
      GrimmorySyncSteps.readingHistory(loaded: 1, total: 1).message
        == "Reading history · 1 of 1 book")
    #expect(
      GrimmorySyncSteps.readingHistory(loaded: 1200, total: 2161).message
        == "Reading history · 1,200 of 2,161 books")
  }

  @Test("sync can reuse saved access token without logging in")
  func syncCanReuseSavedAccessTokenWithoutLoggingIn() async throws {
    let api = FakeGrimmoryApi([])
    let result = try await service(api).sync(
      request: saved.copy { $0.refreshToken = "saved-refresh-token" })
    #expect(api.calls.lastLogin == nil)
    #expect(api.calls.libraries == ["saved-access-token"])
    #expect(api.calls.books == ["saved-access-token"])
    #expect(result.session == nil)
  }

  @Test("sync refreshes saved token when catalog fetch is unauthorized")
  func syncRefreshesSavedTokenWhenCatalogFetchIsUnauthorized() async throws {
    let api = FakeGrimmoryApi([], unauthorized: .libraries)
    let result = try await service(api).sync(request: expired)
    #expect(api.calls.libraries == ["expired-access-token", "fresh-access-token"])
    #expect(api.calls.books == ["fresh-access-token"])
    #expect(api.calls.refreshes == ["saved-refresh-token"])
    #expect(result.session?.accessToken == "fresh-access-token")
    #expect(result.session?.refreshToken == "fresh-refresh-token")
  }

  @Test("sync refreshes saved token when progress upload is unauthorized")
  func syncRefreshesSavedTokenWhenProgressUploadIsUnauthorized() async throws {
    let item = queuedPDF(file: "77", title: "Remote PDF")
    let progress = ReadingProgress(
      itemId: item.id, locatorType: .PAGE, page: 9, percent: 0.4, updatedAtEpochMillis: 1)
    let api = FakeGrimmoryApi([.init(item: item, progress: progress)], unauthorized: .progress)
    let result = try await service(api, reader: reader).sync(request: expired)
    #expect(api.calls.libraries == ["expired-access-token"])
    #expect(api.calls.books == ["expired-access-token"])
    #expect(api.calls.progress == ["expired-access-token", "fresh-access-token"])
    #expect(api.calls.refreshes == ["saved-refresh-token"])
    let synced = reader.getProgress(item: item)
    #expect(synced?.locatorType == .PAGE)
    #expect(synced?.page == 9)
    #expect(synced?.percent == 0.4)
    #expect(synced?.syncState == .CLEAN)
    let update = try single(api.calls.updates)
    #expect(update.bookId == "42")
    #expect(update.bookFileId == "77")
    #expect(result.session?.accessToken == "fresh-access-token")
    #expect(result.session?.refreshToken == "fresh-refresh-token")
  }

  @Test("sync refreshes saved token when journal pull is unauthorized")
  func syncRefreshesSavedTokenWhenJournalPullIsUnauthorized() async throws {
    let api = FakeGrimmoryApi([.init(item: book("book-1"), progress: nil)], unauthorized: .notebook)
    // One book's journal is removed while the book list loads, another before the sign-in is renewed.
    journal.itemIdAnswers.withLock { $0 = [["a", "b", "c"], ["b", "c", "new"], ["c", "new"]] }
    let result = try await service(api, journal: journal).sync(request: expired)
    #expect(api.calls.notebooks == ["expired-access-token", "fresh-access-token"])
    #expect(journal.itemsOfPull.withLock { $0 } == ["a", "b", "c", "new"])
    #expect(api.calls.refreshes == ["saved-refresh-token"])
    #expect(result.session?.accessToken == "fresh-access-token")
    #expect(journal.replaceCount == 1)
  }

  @Test("sync maps Grimmory read status to finished journal cache")
  func syncMapsGrimmoryReadStatusToFinishedJournalCache() async throws {
    let item = book("book-1")
    let api = FakeGrimmoryApi([.init(item: item, progress: nil, readStatus: "READ")])
    try await service(api, journal: journal).sync(request: saved)
    #expect(try single(journal.lastEntries).itemId == item.id)
    #expect(try single(journal.lastEvents).eventType == .FINISHED)
    #expect(try single(journal.lastEvents).itemId == item.id)
  }

  @Test("sync pulls remote progress from grimmory books endpoint")
  func syncPullsRemoteProgressFromGrimmoryBooksEndpoint() async throws {
    let item = book("42", file: "77", pages: 321, title: "Remote EPUB")
    let progress = ReadingProgress(
      itemId: item.id, locatorType: .PERCENT, percent: 0.42, updatedAtEpochMillis: 1_775_046_600_000
    )
    let api = FakeGrimmoryApi([.init(item: item, progress: progress)])
    try await service(api, reader: reader).sync(request: saved)
    let synced = reader.getProgress(item: item)
    #expect(api.calls.books == ["saved-access-token"])
    #expect(synced?.locatorType == .PERCENT)
    #expect(synced?.percent == 0.42)
    #expect(synced?.syncState == .CLEAN)
  }

  @Test("sync clears progress for grimmory item no longer in catalog")
  func syncClearsProgressForGrimmoryItemNoLongerInCatalog() async throws {
    let item = book("legacy-book", library: "legacy-library", title: "Legacy Book")
    writer.setSourceItems([item])
    reader.saveProgress(
      item: item, locator: .init(locatorType: .PERCENT, percent: 0.75), syncState: .CLEAN)
    try await service(FakeGrimmoryApi([]), reader: reader).sync(
      request: saved.copy { $0.displayName = "New Grimmory" })
    #expect(reader.getProgress(item: item) == nil)
  }

  private func syncProgress(_ state: SyncState, reset: Bool, preferences: Bool = false) async throws
    -> FakeGrimmoryApi
  {
    let item = book("42", title: "Remote EPUB")
    reader.saveProgress(
      item: item, locator: .init(locatorType: .PERCENT, percent: 0.75), syncState: state)
    if preferences {
      reader.updateSession(item: item, pageCount: 321, preferences: ["theme": "dark"])
    }
    let api = FakeGrimmoryApi([.init(item: item, progress: nil, isExplicitUnreadReset: reset)])
    try await service(api, reader: reader).sync(request: saved)
    return api
  }

  @Test("sync keeps clean progress when grimmory omits book progress")
  func syncKeepsCleanProgressWhenGrimmoryOmitsBookProgress() async throws {
    let api = try await syncProgress(.CLEAN, reset: false, preferences: true)
    let item = book("42", title: "Remote EPUB")
    let progress = reader.getProgress(item: item)
    #expect(progress?.percent == 0.75)
    #expect(progress?.syncState == .CLEAN)
    let session = reader.getSession(item: item)
    #expect(session?.pageCount == 321)
    #expect(session?.preferences["theme"] == "dark")
    #expect(api.calls.updates.isEmpty)
  }

  @Test("sync clears clean progress when grimmory marks book unread")
  func syncClearsCleanProgressWhenGrimmoryMarksBookUnread() async throws {
    let api = try await syncProgress(.CLEAN, reset: true)
    #expect(reader.getProgress(item: book("42", title: "Remote EPUB")) == nil)
    #expect(api.calls.updates.isEmpty)
  }

  @Test("sync keeps dirty progress when grimmory omits book progress")
  func syncKeepsDirtyProgressWhenGrimmoryOmitsBookProgress() async throws {
    try await checkDirty(reset: false)
  }

  @Test("sync keeps dirty progress when grimmory marks book unread")
  func syncKeepsDirtyProgressWhenGrimmoryMarksBookUnread() async throws {
    try await checkDirty(reset: true)
  }

  private func checkDirty(reset: Bool) async throws {
    let api = try await syncProgress(.DIRTY, reset: reset)
    let progress = reader.getProgress(item: book("42", title: "Remote EPUB"))
    #expect(progress?.percent == 0.75)
    #expect(progress?.syncState == .CLEAN)
    #expect(api.calls.updates.count == 1)
  }

  @MainActor
  @Test func addedRefreshDrainsProgressBeforeThrowing() async {
    let api = FakeGrimmoryApi([], listFailure: GrimmoryError("stopped"))
    var messages: [String] = []
    do {
      _ = try await service(api).refresh(request: saved) { step in
        MainActor.assertIsolated()
        messages.append(step.message)
      }
      Issue.record("Expected failure")
    } catch { #expect(error.localizedDescription == "stopped") }
    #expect(messages == ["Connecting", "Getting the book list"])
    #expect(writer.state.replaceCalls == 0)
  }

  @Test func addedHistoryKeepsInputOrderAcrossFourSlots() async throws {
    let entries = readBooks(7)
    let history = HistoryProbe()
    let api = FakeGrimmoryApi(entries, history: history.load)
    try await service(api, journal: journal).sync(request: saved)
    #expect(history.peak == 4)
    #expect(history.completed.first != "book-1")
    #expect(journal.lastSessions.map(\.itemId) == entries.map(\.item.id))
  }

  @Test func addedCancelledJournalDoesNotBecomeAnUploadWarning() async {
    let api = FakeGrimmoryApi(readBooks(1), history: { _ in throw URLError(.cancelled) })
    await #expect(throws: CancellationError.self) {
      try await service(api, journal: journal).sync(request: saved)
    }
    #expect(writer.state.replaceCalls == 1)
    #expect(journal.replaceCount == 0)
  }

  @Test func fixRound1ParentCancellationDuringHistorySkipsCacheReplacementAndJournalPush() async {
    let item = book("42")
    let repository = GrimmoryRecordingJournalRepository(dirtyEntries: [journalEntry(item, rating: 8)])
    let (requests, pending) = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
    let api = FakeGrimmoryApi([
      .init(item: item, progress: nil, lastReadTime: "2026-10-30T20:00:00Z")
    ]) { _ in
      // The request returns normally even though the parent cancelled it.
      await withCheckedContinuation { response in pending.yield(response) }
      #expect(Task.isCancelled)
      return []
    }
    let sync = Task {
      defer { pending.finish() }
      return try await service(api, journal: repository).sync(request: saved)
    }
    for await response in requests {
      sync.cancel()
      response.resume()
    }
    await #expect(throws: CancellationError.self) { try await sync.value }
    #expect(api.calls.histories == ["42"])
    #expect(repository.replaceCount == 0)
    #expect(repository.dirtyEntryReadCount == 0)
  }

  @Test func addedMissingCredentialsPreserveBothErrors() async {
    let subject = service(FakeGrimmoryApi([]))
    let input = login.copy { $0.password = "  " }
    do {
      _ = try await subject.connect(request: input)
      Issue.record("Expected missing credentials")
    } catch {
      #expect(
        error.localizedDescription
          == "A Grimmory connection requires a password or saved access token.")
    }
    do {
      try await subject.sync(request: input)
      Issue.record("Expected missing credentials")
    } catch {
      #expect(
        error.localizedDescription == "A Grimmory sync requires a password or saved access token.")
    }
  }
}

private func readBooks(_ count: Int) -> [GrimmoryBookCatalogEntry] {
  (1...count).map {
    .init(item: book("book-\($0)"), progress: nil, lastReadTime: "2026-10-30T20:00:00Z")
  }
}

private let library = Library(
  id: SourceType.GRIMMORY.remoteLibraryId("g-books"), sourceType: .GRIMMORY, title: "Books",
  remoteId: "g-books")
private func book(
  _ id: String, library: String = "g-books", format: FormatType = .EPUB,
  file: String? = nil, pages: Int? = nil, title: String = "Book"
) -> ReadableItem {
  ReadableItem(
    id: SourceType.GRIMMORY.remoteItemId(id), sourceType: .GRIMMORY,
    libraryId: SourceType.GRIMMORY.remoteLibraryId(library), remoteId: id, remoteFileId: file,
    remoteFileType: format.rawValue, title: title, format: format, pageCount: pages)
}

private final class RecordingRemoteCatalogWriter: RemoteCatalogWriter {
  struct State: Sendable {
    var stored: StoredRemoteCatalog?
    var replacedSourceType: SourceType?
    var libraries: [LibraryEntity] = []
    var items: [ReadableItemEntity] = []
    var sourceItems: [ReadableItem] = []
    var replaceCalls = 0
    var deltas: [RemoteCatalogDelta] = []
  }
  private let storage = Mutex(State())
  var state: State { storage.withLock { $0 } }
  func store(_ item: ReadableItem) {
    storage.withLock {
      $0.stored = StoredRemoteCatalog(
        libraries: [library.toEntity()], items: [item.toEntity(updatedAtEpochMillis: 5)])
    }
  }
  func rememberCatalog() {
    storage.withLock { $0.stored = StoredRemoteCatalog(libraries: $0.libraries, items: $0.items) }
  }
  func setSourceItems(_ items: [ReadableItem]) { storage.withLock { $0.sourceItems = items } }
  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] {
    state.sourceItems.filter { $0.sourceType == sourceType }
  }
  func getStoredSourceCatalog(sourceType: SourceType) async throws -> StoredRemoteCatalog? {
    state.stored
  }
  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    storage.withLock {
      $0.replaceCalls += 1
      $0.replacedSourceType = sourceType
      $0.libraries = libraries
      $0.items = items
    }
  }
  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {
    storage.withLock {
      $0.deltas.append(delta)
      $0.replacedSourceType = delta.sourceType
      $0.libraries = delta.libraries
      $0.items = delta.upsertItems
    }
  }
}

private final class FakeGrimmoryApi: StubGrimmoryApi {
  enum Unauthorized { case libraries, progress, notebook }
  struct Calls: Sendable {
    var lastLogin: [String]?
    var libraries = [String]()
    var books = [String]()
    var detail = [String]()
    var updates = [GrimmoryProgressUpdate]()
    var progress = [String]()
    var refreshes = [String]()
    var notebooks = [String]()
    var histories = [String]()
    var bookListOnMain: Bool?
  }
  private let records = Mutex(Calls())
  var calls: Calls { records.withLock { $0 } }
  let entries: [GrimmoryBookCatalogEntry]
  let details: ModelStringMap<GrimmoryBookCatalogEntry>
  let unauthorized: Unauthorized?
  let progressFailure: (any Error)?
  let listFailure: (any Error)?
  let history: @Sendable (String) async throws -> [GrimmoryReadingSessionDto]
  init(
    _ entries: [GrimmoryBookCatalogEntry], details: ModelStringMap<GrimmoryBookCatalogEntry> = [:],
    unauthorized: Unauthorized? = nil, progressFailure: (any Error)? = nil,
    listFailure: (any Error)? = nil,
    history: @escaping @Sendable (String) async throws -> [GrimmoryReadingSessionDto] = { _ in [] }
  ) {
    self.entries = entries
    self.details = details
    self.unauthorized = unauthorized
    self.progressFailure = progressFailure
    self.listFailure = listFailure
    self.history = history
  }
  func login(username: String, password: String) async throws -> GrimmorySession {
    records.withLock { $0.lastLogin = [username, password] }
    return .init(accessToken: "access-token", refreshToken: "refresh-token")
  }
  func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    records.withLock { $0.refreshes.append(refreshToken) }
    return .init(accessToken: "fresh-access-token", refreshToken: "fresh-refresh-token")
  }
  func getLibraries(accessToken: String) async throws -> [Library] {
    records.withLock { $0.libraries.append(accessToken) }
    if unauthorized == .libraries && accessToken == "expired-access-token" {
      throw GrimmoryUnauthorizedException()
    }
    return [library]
  }
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] {
    records.withLock { $0.books.append(accessToken) }
    return entries.map(\.item).filter {
      $0.libraryId == SourceType.GRIMMORY.remoteLibraryId(libraryId)
    }
  }
  func getAllBookEntries(accessToken: String) async throws -> [GrimmoryBookCatalogEntry] {
    records.withLock {
      $0.books.append(accessToken)
      $0.bookListOnMain = Thread.isMainThread
    }
    if let listFailure { throw listFailure }
    return entries
  }
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry? {
    records.withLock { $0.detail.append("\(accessToken):\(bookId)") }
    return details[bookId] ?? entries.first { $0.item.remoteId == bookId }
  }
  func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws {
    records.withLock { $0.progress.append(accessToken) }
    if unauthorized == .progress && accessToken == "expired-access-token" {
      throw GrimmoryUnauthorizedException()
    }
    if let progressFailure { throw progressFailure }
    records.withLock { $0.updates.append(progress) }
  }
  func getNotebookEntriesExport(accessToken: String, types: [String], search: String?, sort: String)
    async throws -> [GrimmoryNotebookEntryDto]
  {
    records.withLock { $0.notebooks.append(accessToken) }
    if unauthorized == .notebook && accessToken == "expired-access-token" {
      throw GrimmoryUnauthorizedException()
    }
    return []
  }
  func getReadingSessionsForBook(accessToken: String, bookId: String, pageSize: Int) async throws
    -> [GrimmoryReadingSessionDto]
  {
    records.withLock { $0.histories.append(bookId) }
    return try await history(bookId)
  }
}

private final class HistoryProbe: Sendable {
  private let state = Mutex((active: 0, peak: 0, completed: [String]()))
  var peak: Int { state.withLock { $0.peak } }
  var completed: [String] { state.withLock { $0.completed } }

  func load(_ id: String) async throws -> [GrimmoryReadingSessionDto] {
    state.withLock {
      $0.active += 1
      $0.peak = max($0.peak, $0.active)
    }
    defer {
      state.withLock {
        $0.active -= 1
        $0.completed.append(id)
      }
    }
    // Hold the first wave until all four slots are occupied, then let book 1 finish last.
    let deadline = ContinuousClock.now + .seconds(3)
    while peak < 4 || (id == "book-1" && completed.count < 6) {
      if ContinuousClock.now >= deadline { throw GrimmoryError("History requests did not overlap") }
      try await Task.sleep(for: .milliseconds(1))
    }
    return [
      .init(
        startTime: "2026-04-21T10:00:00Z", endTime: "2026-04-21T10:30:00Z", startProgress: 25,
        endProgress: 100)
    ]
  }
}
