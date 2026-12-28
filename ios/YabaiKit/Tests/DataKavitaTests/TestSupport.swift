import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataKavita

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
// Each fake belongs to one test and is used sequentially by that test's task.
class TestKavitaApi: KavitaApi, @unchecked Sendable {
  func login(username: String, password: String) async throws -> KavitaSession {
    throw KavitaError("Unused")
  }
  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  { throw KavitaError("Unused") }
  func loginWithApiKey(apiKey: String) async throws -> KavitaSession {
    throw KavitaUnauthorizedException(KAVITA_API_KEY_REJECTED_MESSAGE)
  }
  func getLibraries(accessToken: String) async throws -> [Library] { [] }
  func getCurrentUserId(accessToken: String) async throws -> Int? { nil }
  func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry] { [] }
  func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  { [] }
  func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto {
    KavitaProgressDto()
  }
  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  { KavitaChapterInfoDto() }
  func getChapterDetailPlus(accessToken: String, chapterId: Int) async throws
    -> KavitaChapterDetailPlusDto
  { KavitaChapterDetailPlusDto() }
  func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws {}
  func updateChapterRating(accessToken: String, seriesId: Int, chapterId: Int, rating: Float)
    async throws
  {}
  func updateChapterReview(accessToken: String, seriesId: Int, chapterId: Int, body: String?)
    async throws -> KavitaUserReviewDto
  { KavitaUserReviewDto() }
  func deleteChapterReview(accessToken: String, chapterId: Int) async throws {}
  func getAllReviews(accessToken: String, userId: Int?) async throws -> [KavitaUserReviewDto] { [] }
  func getReadingHistory(accessToken: String, libraryId: Int) async throws
    -> [KavitaReadingHistoryItemDto]
  { [] }
  func downloadPageImage(accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?)
    async throws -> Data
  { Data() }
  func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data { Data() }
  func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws -> Data {
    Data()
  }
  func downloadChapter(accessToken: String, chapterId: String, apiKey: String?, destination: URL)
    async throws
  {}
}
final class FakeKavitaApi: TestKavitaApi, @unchecked Sendable {
  let currentUserId: Int?
  let reviews: [KavitaUserReviewDto]
  let reviewFailure: (any Error)?
  let historyByLibrary: [Int: [KavitaReadingHistoryItemDto]]
  let historyFailuresByLibrary: [Int: any Error]
  let chapterInfo: KavitaChapterInfoDto
  let chapterInfoFailures: [String: any Error]
  let chapterDetails: [Int: KavitaChapterDetailPlusDto]
  let chapterDetailFailures: [Int: any Error]
  init(
    currentUserId: Int? = nil, reviews: [KavitaUserReviewDto] = [],
    reviewFailure: (any Error)? = nil,
    historyByLibrary: [Int: [KavitaReadingHistoryItemDto]] = [:],
    historyFailuresByLibrary: [Int: any Error] = [:],
    chapterInfo: KavitaChapterInfoDto = KavitaChapterInfoDto(),
    chapterInfoFailures: [String: any Error] = [:],
    chapterDetails: [Int: KavitaChapterDetailPlusDto] = [:],
    chapterDetailFailures: [Int: any Error] = [:]
  ) {
    self.currentUserId = currentUserId
    self.reviews = reviews
    self.reviewFailure = reviewFailure
    self.historyByLibrary = historyByLibrary
    self.historyFailuresByLibrary = historyFailuresByLibrary
    self.chapterInfo = chapterInfo
    self.chapterInfoFailures = chapterInfoFailures
    self.chapterDetails = chapterDetails
    self.chapterDetailFailures = chapterDetailFailures
  }
  var requestedReviewUserId: Int?, requestedHistoryLibraries: [Int] = [],
    requestedChapterDetailIds: [Int] = [], calls: [String] = []
  var updatedRatingSeriesId: Int?, updatedRatingChapterId: Int?, updatedRating: Float?,
    updatedReviewBody: String?, deletedReviewChapterId: Int?
  var cancelAfterReview = false
  override func getCurrentUserId(accessToken: String) async throws -> Int? { currentUserId }
  override func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool)
    async throws -> KavitaChapterInfoDto
  {
    if let error = chapterInfoFailures[chapterId] { throw error }
    return chapterInfo
  }
  override func getChapterDetailPlus(accessToken: String, chapterId: Int) async throws
    -> KavitaChapterDetailPlusDto
  {
    requestedChapterDetailIds.append(chapterId)
    if let error = chapterDetailFailures[chapterId] { throw error }
    return chapterDetails[chapterId] ?? KavitaChapterDetailPlusDto()
  }
  override func updateChapterRating(
    accessToken: String, seriesId: Int, chapterId: Int, rating: Float
  ) async throws {
    calls.append("update-rating:\(chapterId):\(rating)")
    updatedRatingSeriesId = seriesId
    updatedRatingChapterId = chapterId
    updatedRating = rating
  }
  override func updateChapterReview(
    accessToken: String, seriesId: Int, chapterId: Int, body: String?
  ) async throws -> KavitaUserReviewDto {
    calls.append("update-review:\(chapterId):\(body ?? "")")
    updatedReviewBody = body
    if cancelAfterReview { withUnsafeCurrentTask { $0?.cancel() } }
    return KavitaUserReviewDto(body: body, seriesId: seriesId, chapterId: chapterId)
  }
  override func deleteChapterReview(accessToken: String, chapterId: Int) async throws {
    calls.append("delete-review:\(chapterId)")
    deletedReviewChapterId = chapterId
    updatedReviewBody = nil
  }
  override func getAllReviews(accessToken: String, userId: Int?) async throws
    -> [KavitaUserReviewDto]
  {
    requestedReviewUserId = userId
    if let reviewFailure { throw reviewFailure }
    return reviews
  }
  override func getReadingHistory(accessToken: String, libraryId: Int) async throws
    -> [KavitaReadingHistoryItemDto]
  {
    requestedHistoryLibraries.append(libraryId)
    if let error = historyFailuresByLibrary[libraryId] { throw error }
    return historyByLibrary[libraryId] ?? []
  }
}
final class RecordingJournalRepository: JournalRepository, @unchecked Sendable {
  var readClean: @Sendable () -> [ItemJournalEntry] = { [] }
  var pullAtReplacement: JournalPull?
  func getCleanJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    readClean().filter { $0.sourceType == sourceType }
  }
  let dirtyEntries: [ItemJournalEntry]
  init(dirtyEntries: [ItemJournalEntry] = []) { self.dirtyEntries = dirtyEntries }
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
  func observeSnapshot() -> ModelFlow<JournalSnapshot> {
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
    dirtyEntries.filter { $0.sourceType == sourceType }
  }
  func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {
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
func readableItem(sourceType: SourceType, remoteId: String, format: FormatType = .CBZ)
  -> ReadableItem
{
  ReadableItem(
    id: "\(sourceType.rawValue.lowercased()):item:\(remoteId)", sourceType: sourceType,
    libraryId: "\(sourceType.rawValue.lowercased()):library:1",
    remoteId: remoteId, title: "Item \(remoteId)", format: format,
    kind: format == .CBZ || format == .CBR ? .COMIC : .BOOK, pageCount: 20)
}
func journalEntry(
  item: ReadableItem, rating: Int?, reviewText: String, remoteEntryId: String? = nil
) -> ItemJournalEntry {
  ItemJournalEntry(
    itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId, itemTitle: item.title,
    coverUrl: item.coverUrl,
    itemKind: item.kind, format: item.format, rating: rating, reviewText: reviewText,
    reviewedAtEpochMillis: 100, updatedAtEpochMillis: 200,
    remoteEntryId: remoteEntryId, syncState: .DIRTY)
}

func assertEquals(
  _ expected: Float, _ actual: Float, _ tolerance: Float,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(abs(expected - actual) <= tolerance, sourceLocation: sourceLocation)
}
