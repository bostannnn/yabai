import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataGrimmory

func assertEquals<T: Equatable>(
  _ expected: T, _ actual: T, sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(expected == actual, sourceLocation: sourceLocation)
}
func assertEquals(
  _ expected: Double, _ actual: Double, _ tolerance: Double,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(abs(expected - actual) <= tolerance, sourceLocation: sourceLocation)
}
func assertTrue(_ value: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value, sourceLocation: sourceLocation)
}
func assertFalse(_ value: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(!value, sourceLocation: sourceLocation)
}
func assertNil<T>(_ value: T?, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value == nil, sourceLocation: sourceLocation)
}
func assertNotNil<T>(_ value: T?, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value != nil, sourceLocation: sourceLocation)
}
func testFailure<T>(_ message: String) -> T { fatalError(message) }
extension Array {
  func single(sourceLocation: SourceLocation = #_sourceLocation) -> Element {
    #expect(count == 1, sourceLocation: sourceLocation)
    return first!
  }
}
func testJSON(_ text: String) throws -> GrimmoryJSON { try GrimmoryJSON.parse(Data(text.utf8)) }
func testDecode<T: Decodable>(_ type: T.Type, _ text: String) throws -> T {
  try grimmoryDecode(type, from: Data(text.utf8))
}
func testEncode(_ value: any GrimmoryWireValue) throws -> String { try value.grimmoryWireJSON() }
extension GrimmoryJSON {
  var double: Double { Double(content ?? "")! }
}

actor RecordingJournalRepository: JournalRepository {
  var pullAtReplacement: JournalPull?
  private var readClean: (@Sendable () async -> [ItemJournalEntry])?
  func onCleanRead(_ read: @escaping @Sendable () async -> [ItemJournalEntry]) { readClean = read }
  let dirtyEntries: [ItemJournalEntry]
  let dirtySessions: [JournalReadingSession]
  let cleanEntries: [ItemJournalEntry]
  init(
    dirtyEntries: [ItemJournalEntry] = [], dirtySessions: [JournalReadingSession] = [],
    cleanEntries: [ItemJournalEntry] = []
  ) {
    self.dirtyEntries = dirtyEntries
    self.dirtySessions = dirtySessions
    self.cleanEntries = cleanEntries
  }
  var markedSessionSyncStates: [String: SyncState] = [:]
  func getCleanJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    let entries = await readClean?() ?? cleanEntries
    return entries.filter { $0.sourceType == sourceType }
  }
  func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws
    -> [JournalReadingSession]
  { dirtySessions.filter { $0.sourceType == sourceType && markedSessionSyncStates[$0.id] != .CLEAN } }
  func markReadingSessionSyncState(sessionId: String, syncState: SyncState) async throws {
    try Task.checkCancellation()
    markedSessionSyncStates[sessionId] = syncState
  }

  var replacedSourceType: SourceType?, replacedEvents: [JournalReadingEvent] = [],
    replacedEntries: [ItemJournalEntry] = [], replacedSessions: [JournalReadingSession] = []
  var replacedPreserveReviewFieldsWhenIncomingBlank: Bool?,
    replacedPreserveRatingWhenIncomingBlank: Bool?,
    replacedPreserveReadingEventsWhenIncomingIncomplete: Bool?,
    replacedPreserveReadingSessionsWhenIncomingIncomplete: Bool?
  var replacedReadingEventReplacementItemIds: ModelStringSet?,
    replacedReadingSessionReplacementItemIds: ModelStringSet?,
    replacedJournalEntryReplacementItemIds: ModelStringSet?
  var replacedPreserveRatingOnlyEntriesWhenIncomingMissing: Bool?,
    replacedRatingOnlyPreservationExcludedItemIds: ModelStringSet?
  var markedSyncStates: [String: SyncState] = [:], remoteReviewNoteIds: [String: String?] = [:]
  nonisolated func observeSnapshot() -> ModelFlow<JournalSnapshot> {
    ModelFlow {
      AsyncThrowingStream {
        $0.yield(JournalSnapshot())
        $0.finish()
      }
    }
  }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
  func deleteItemJournal(itemId: String) async throws {}
  func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    dirtyEntries.filter { $0.sourceType == sourceType && markedSyncStates[$0.itemId] != .CLEAN }
  }
  func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {
    try Task.checkCancellation()
    markedSyncStates[itemId] = syncState
  }
  func updateJournalEntryRemoteReviewNoteId(itemId: String, remoteReviewNoteId: String?)
    async throws
  { remoteReviewNoteIds[itemId] = remoteReviewNoteId }
  func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession],
    preserveReviewFieldsWhenIncomingBlank: Bool, preserveRatingWhenIncomingBlank: Bool,
    preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?
  ) async throws {
    pullAtReplacement = JournalPull.current
    replacedSourceType = sourceType
    replacedEvents = events
    replacedEntries = entries
    replacedSessions = sessions
    replacedPreserveReviewFieldsWhenIncomingBlank = preserveReviewFieldsWhenIncomingBlank
    replacedPreserveRatingWhenIncomingBlank = preserveRatingWhenIncomingBlank
    replacedPreserveReadingEventsWhenIncomingIncomplete =
      preserveReadingEventsWhenIncomingIncomplete
    replacedPreserveReadingSessionsWhenIncomingIncomplete =
      preserveReadingSessionsWhenIncomingIncomplete
    replacedReadingEventReplacementItemIds = readingEventReplacementItemIds
    replacedReadingSessionReplacementItemIds = readingSessionReplacementItemIds
    replacedJournalEntryReplacementItemIds = journalEntryReplacementItemIds
    replacedPreserveRatingOnlyEntriesWhenIncomingMissing =
      preserveRatingOnlyEntriesWhenIncomingMissing
    replacedRatingOnlyPreservationExcludedItemIds = ratingOnlyPreservationExcludedItemIds
  }
}
actor FakeGrimmoryApi: GrimmoryApi {
  let notesByBook: [String: [GrimmoryBookNoteV2Dto]]
  let sessionsByBook: [String: [GrimmoryReadingSessionDto]]
  let sessionFailuresByBook: [String: any Error]
  let notebookEntries: [GrimmoryNotebookEntryDto]
  let notebookFailure: (any Error)?
  let createdNoteId: Int64?
  let ratingFailure: (any Error)?
  init(
    notesByBook: [String: [GrimmoryBookNoteV2Dto]] = [:],
    sessionsByBook: [String: [GrimmoryReadingSessionDto]] = [:],
    sessionFailuresByBook: [String: any Error] = [:],
    notebookEntries: [GrimmoryNotebookEntryDto] = [], notebookFailure: (any Error)? = nil,
    createdNoteId: Int64? = 2, ratingFailure: (any Error)? = nil
  ) {
    self.notesByBook = notesByBook
    self.sessionsByBook = sessionsByBook
    self.sessionFailuresByBook = sessionFailuresByBook
    self.notebookEntries = notebookEntries
    self.notebookFailure = notebookFailure
    self.createdNoteId = createdNoteId
    self.ratingFailure = ratingFailure
  }
  var updatedRating: Int?, updatedNoteId: String?, updatedNoteContent: String?,
    createdNoteContent: String?
  var deletedNoteIds: [String] = [], requestedNotesForBooks: [String] = [],
    requestedSessionsForBooks: [String] = []
  var requestedNotebookTypes: [String] = [], requestedNotebookSearch: String?
  var createdReadingSessions: [GrimmoryReadingSessionRequest] = []
  var createdNoteCount = 0
  private var cancelOnAcceptance = false
  func cancelAfterNextUpload() { cancelOnAcceptance = true }
  private func uploadAccepted() {
    guard cancelOnAcceptance else { return }
    cancelOnAcceptance = false
    withUnsafeCurrentTask { $0?.cancel() }
  }
  var overlapUploads = false
  func allowOverlap() { overlapUploads = true }
  func login(username: String, password: String) async throws -> GrimmorySession {
    throw GrimmoryError("Unused")
  }
  func getLibraries(accessToken: String) async throws -> [Library] { [] }
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] { [] }
  nonisolated func bookContentUrl(bookId: String, bookType: String?) -> String {
    "content/\(bookId)"
  }
  nonisolated func bookCoverUrl(bookId: String) -> String { "cover/\(bookId)" }
  func updatePersonalRating(accessToken: String, bookId: String, rating: Int) async throws
    -> GrimmoryPersonalRatingResponseDto
  {
    if let ratingFailure { throw ratingFailure }
    updatedRating = rating
    return GrimmoryPersonalRatingResponseDto(bookId: Int64(bookId), personalRating: rating)
  }
  func resetPersonalRating(accessToken: String, bookId: String) async throws
    -> GrimmoryPersonalRatingResponseDto?
  { GrimmoryPersonalRatingResponseDto(bookId: Int64(bookId)) }
  func getReadingSessionsForBook(accessToken: String, bookId: String, pageSize: Int) async throws
    -> [GrimmoryReadingSessionDto]
  {
    requestedSessionsForBooks.append(bookId)
    if let error = sessionFailuresByBook[bookId] { throw error }
    return sessionsByBook[bookId] ?? []
  }
  func createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest)
    async throws
  {
    if overlapUploads { for _ in 0..<50 { await Task.yield() } }
    createdReadingSessions.append(session)
    uploadAccepted()
  }
  func getBookNotesV2(accessToken: String, bookId: String) async throws -> [GrimmoryBookNoteV2Dto] {
    requestedNotesForBooks.append(bookId)
    return notesByBook[bookId] ?? []
  }
  func getNotebookEntriesExport(accessToken: String, types: [String], search: String?, sort: String)
    async throws -> [GrimmoryNotebookEntryDto]
  {
    requestedNotebookTypes = types
    requestedNotebookSearch = search
    if let notebookFailure { throw notebookFailure }
    return notebookEntries
  }
  func updateBookNoteV2(
    accessToken: String, noteId: String, noteContent: String, chapterTitle: String, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto {
    updatedNoteId = noteId
    updatedNoteContent = noteContent
    return GrimmoryBookNoteV2Dto(
      id: Int64(noteId), noteContent: noteContent, chapterTitle: chapterTitle)
  }
  func createBookNoteV2(
    accessToken: String, bookId: String, cfi: String, noteContent: String, chapterTitle: String,
    selectedText: String?, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto {
    if overlapUploads { for _ in 0..<50 { await Task.yield() } }
    createdNoteCount += 1
    createdNoteContent = noteContent
    uploadAccepted()
    return GrimmoryBookNoteV2Dto(
      id: createdNoteId, noteContent: noteContent, chapterTitle: chapterTitle)
  }
  func deleteBookNoteV2(accessToken: String, noteId: String) async throws {
    deletedNoteIds.append(noteId)
  }
}
func readableItem(sourceType: SourceType = .GRIMMORY, remoteId: String, format: FormatType = .CBZ)
  -> ReadableItem
{
  ReadableItem(
    id: "\(rootLower(sourceType.rawValue)):item:\(remoteId)", sourceType: sourceType,
    libraryId: "\(rootLower(sourceType.rawValue)):library:1", remoteId: remoteId,
    title: "Item \(remoteId)", format: format,
    kind: format == .CBZ || format == .CBR ? .COMIC : .BOOK, pageCount: 20)
}
func journalEntry(item: ReadableItem, rating: Int?, reviewText: String) -> ItemJournalEntry {
  ItemJournalEntry(
    itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId, itemTitle: item.title,
    coverUrl: item.coverUrl, itemKind: item.kind, format: item.format, rating: rating,
    reviewText: reviewText, reviewedAtEpochMillis: 100, updatedAtEpochMillis: 200, syncState: .DIRTY
  )
}
func pulledEntry(item: ReadableItem, readAt: String, rating: Int? = nil) -> ItemJournalEntry {
  journalEntry(item: item, rating: rating, reviewText: "").copy {
    $0.remoteUpdatedAtEpochMillis = toServerEpochMillisOrNull(readAt)
    $0.syncState = .CLEAN
  }
}
func journalSession(item: ReadableItem) -> JournalReadingSession {
  JournalReadingSession(
    id: "local:\(item.id):1000:601000", itemId: item.id, sourceType: item.sourceType,
    libraryId: item.libraryId, itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind,
    format: item.format, mediaType: item.journalMediaType(), startedAtEpochMillis: 1000,
    endedAtEpochMillis: 601000, durationMillis: 600000, fromPercent: 0.1, toPercent: 0.4,
    fromPage: 2, toPage: 8, pageCount: item.pageCount, syncState: .DIRTY)
}
func caughtError(_ block: () async throws -> Void) async -> (any Error)? {
  do {
    try await block()
    return nil
  } catch { return error }
}
func assertEquals(
  _ expected: Float, _ actual: Float, _ tolerance: Float,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(abs(expected - actual) <= tolerance, sourceLocation: sourceLocation)
}
