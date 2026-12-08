import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryApi.kt.

public struct GrimmorySession: Hashable, Sendable, ModelCopying {
  public var `accessToken`: String
  public var `refreshToken`: String
  public var `isDefaultPassword`: Bool
  public init(accessToken: String, refreshToken: String, isDefaultPassword: Bool = false) {
    self.`accessToken` = `accessToken`
    self.`refreshToken` = `refreshToken`
    self.`isDefaultPassword` = `isDefaultPassword`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`accessToken`) == textKey(rhs.`accessToken`)
      && textKey(lhs.`refreshToken`) == textKey(rhs.`refreshToken`)
      && lhs.`isDefaultPassword` == rhs.`isDefaultPassword`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`accessToken`))
    hasher.combine(textKey(`refreshToken`))
    hasher.combine(`isDefaultPassword`)
  }
}

public struct GrimmoryEpubProgressUpdate: Hashable, Sendable, ModelCopying {
  public var `bookId`: String
  public var `bookFileId`: String?
  public var `cfi`: String
  public var `href`: String?
  public var `percent`: Double
  public var `ttsPositionCfi`: String?
  public init(
    bookId: String, bookFileId: String?, cfi: String, href: String? = nil, percent: Double,
    ttsPositionCfi: String? = nil
  ) {
    self.`bookId` = `bookId`
    self.`bookFileId` = `bookFileId`
    self.`cfi` = `cfi`
    self.`href` = `href`
    self.`percent` = `percent`
    self.`ttsPositionCfi` = `ttsPositionCfi`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`bookId`) == textKey(rhs.`bookId`)
      && lhs.`bookFileId`.map(textKey) == rhs.`bookFileId`.map(textKey)
      && textKey(lhs.`cfi`) == textKey(rhs.`cfi`)
      && lhs.`href`.map(textKey) == rhs.`href`.map(textKey) && lhs.`percent` == rhs.`percent`
      && lhs.`ttsPositionCfi`.map(textKey) == rhs.`ttsPositionCfi`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`bookId`))
    hasher.combine(`bookFileId`.map(textKey))
    hasher.combine(textKey(`cfi`))
    hasher.combine(`href`.map(textKey))
    hasher.combine(`percent`)
    hasher.combine(`ttsPositionCfi`.map(textKey))
  }
}

public struct GrimmoryProgressUpdate: Hashable, Sendable, ModelCopying {
  public var `bookId`: String
  public var `bookFileId`: String?
  public var `bookType`: String?
  public var `positionData`: String?
  public var `positionHref`: String?
  public var `percent`: Double
  public var `contentSourceProgressPercent`: Double?
  public var `ttsPositionCfi`: String?
  public var `isFinished`: Bool
  public var `clearsFinishedState`: Bool
  public var `updatedAtEpochMillis`: Int64?
  public init(
    bookId: String, bookFileId: String?, bookType: String?, positionData: String?,
    positionHref: String? = nil, percent: Double, contentSourceProgressPercent: Double? = nil,
    ttsPositionCfi: String? = nil, isFinished: Bool = false, clearsFinishedState: Bool = false,
    updatedAtEpochMillis: Int64? = nil
  ) {
    self.`bookId` = `bookId`
    self.`bookFileId` = `bookFileId`
    self.`bookType` = `bookType`
    self.`positionData` = `positionData`
    self.`positionHref` = `positionHref`
    self.`percent` = `percent`
    self.`contentSourceProgressPercent` = `contentSourceProgressPercent`
    self.`ttsPositionCfi` = `ttsPositionCfi`
    self.`isFinished` = `isFinished`
    self.`clearsFinishedState` = `clearsFinishedState`
    self.`updatedAtEpochMillis` = `updatedAtEpochMillis`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`bookId`) == textKey(rhs.`bookId`)
      && lhs.`bookFileId`.map(textKey) == rhs.`bookFileId`.map(textKey)
      && lhs.`bookType`.map(textKey) == rhs.`bookType`.map(textKey)
      && lhs.`positionData`.map(textKey) == rhs.`positionData`.map(textKey)
      && lhs.`positionHref`.map(textKey) == rhs.`positionHref`.map(textKey)
      && lhs.`percent` == rhs.`percent`
      && lhs.`contentSourceProgressPercent` == rhs.`contentSourceProgressPercent`
      && lhs.`ttsPositionCfi`.map(textKey) == rhs.`ttsPositionCfi`.map(textKey)
      && lhs.`isFinished` == rhs.`isFinished`
      && lhs.`clearsFinishedState` == rhs.`clearsFinishedState`
      && lhs.`updatedAtEpochMillis` == rhs.`updatedAtEpochMillis`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`bookId`))
    hasher.combine(`bookFileId`.map(textKey))
    hasher.combine(`bookType`.map(textKey))
    hasher.combine(`positionData`.map(textKey))
    hasher.combine(`positionHref`.map(textKey))
    hasher.combine(`percent`)
    hasher.combine(`contentSourceProgressPercent`)
    hasher.combine(`ttsPositionCfi`.map(textKey))
    hasher.combine(`isFinished`)
    hasher.combine(`clearsFinishedState`)
    hasher.combine(`updatedAtEpochMillis`)
  }
}

public struct GrimmoryReadingSessionRequest: Hashable, Sendable, ModelCopying {
  public var `bookId`: Int64
  public var `bookType`: String?
  public var `startTime`: String
  public var `endTime`: String
  public var `durationSeconds`: Int
  public var `durationFormatted`: String?
  public var `startProgress`: Float?
  public var `endProgress`: Float?
  public var `progressDelta`: Float?
  public var `startLocation`: String?
  public var `endLocation`: String?
  public init(
    bookId: Int64, bookType: String?, startTime: String, endTime: String, durationSeconds: Int,
    durationFormatted: String?, startProgress: Float?, endProgress: Float?, progressDelta: Float?,
    startLocation: String?, endLocation: String?
  ) {
    self.`bookId` = `bookId`
    self.`bookType` = `bookType`
    self.`startTime` = `startTime`
    self.`endTime` = `endTime`
    self.`durationSeconds` = `durationSeconds`
    self.`durationFormatted` = `durationFormatted`
    self.`startProgress` = `startProgress`
    self.`endProgress` = `endProgress`
    self.`progressDelta` = `progressDelta`
    self.`startLocation` = `startLocation`
    self.`endLocation` = `endLocation`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookId` == rhs.`bookId` && lhs.`bookType`.map(textKey) == rhs.`bookType`.map(textKey)
      && textKey(lhs.`startTime`) == textKey(rhs.`startTime`)
      && textKey(lhs.`endTime`) == textKey(rhs.`endTime`)
      && lhs.`durationSeconds` == rhs.`durationSeconds`
      && lhs.`durationFormatted`.map(textKey) == rhs.`durationFormatted`.map(textKey)
      && lhs.`startProgress` == rhs.`startProgress` && lhs.`endProgress` == rhs.`endProgress`
      && lhs.`progressDelta` == rhs.`progressDelta`
      && lhs.`startLocation`.map(textKey) == rhs.`startLocation`.map(textKey)
      && lhs.`endLocation`.map(textKey) == rhs.`endLocation`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookId`)
    hasher.combine(`bookType`.map(textKey))
    hasher.combine(textKey(`startTime`))
    hasher.combine(textKey(`endTime`))
    hasher.combine(`durationSeconds`)
    hasher.combine(`durationFormatted`.map(textKey))
    hasher.combine(`startProgress`)
    hasher.combine(`endProgress`)
    hasher.combine(`progressDelta`)
    hasher.combine(`startLocation`.map(textKey))
    hasher.combine(`endLocation`.map(textKey))
  }
}

public struct GrimmoryBookCatalogEntry: Hashable, Sendable, ModelCopying {
  public var `item`: ReadableItem
  public var `progress`: ReadingProgress?
  public var `isExplicitUnreadReset`: Bool
  public var `personalRating`: Int?
  public var `readStatus`: String?
  public var `dateFinished`: String?
  public var `lastReadTime`: String?
  public init(
    item: ReadableItem, progress: ReadingProgress?, isExplicitUnreadReset: Bool = false,
    personalRating: Int? = nil, readStatus: String? = nil, dateFinished: String? = nil,
    lastReadTime: String? = nil
  ) {
    self.`item` = `item`
    self.`progress` = `progress`
    self.`isExplicitUnreadReset` = `isExplicitUnreadReset`
    self.`personalRating` = `personalRating`
    self.`readStatus` = `readStatus`
    self.`dateFinished` = `dateFinished`
    self.`lastReadTime` = `lastReadTime`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`item` == rhs.`item` && lhs.`progress` == rhs.`progress`
      && lhs.`isExplicitUnreadReset` == rhs.`isExplicitUnreadReset`
      && lhs.`personalRating` == rhs.`personalRating`
      && lhs.`readStatus`.map(textKey) == rhs.`readStatus`.map(textKey)
      && lhs.`dateFinished`.map(textKey) == rhs.`dateFinished`.map(textKey)
      && lhs.`lastReadTime`.map(textKey) == rhs.`lastReadTime`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`item`)
    hasher.combine(`progress`)
    hasher.combine(`isExplicitUnreadReset`)
    hasher.combine(`personalRating`)
    hasher.combine(`readStatus`.map(textKey))
    hasher.combine(`dateFinished`.map(textKey))
    hasher.combine(`lastReadTime`.map(textKey))
  }
}

public protocol GrimmoryApi: Sendable {
  func login(username: String, password: String) async throws -> GrimmorySession
  func refreshSession(refreshToken: String) async throws -> GrimmorySession
  func getLibraries(accessToken: String) async throws -> [Library]
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem]
  func getBookEntries(accessToken: String, libraryId: String) async throws
    -> [GrimmoryBookCatalogEntry]
  func getAllBookEntries(accessToken: String) async throws -> [GrimmoryBookCatalogEntry]
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry?
  func getBookDescription(accessToken: String, bookId: String) async throws -> String?
  func updateEpubProgress(accessToken: String, progress: GrimmoryEpubProgressUpdate) async throws
  func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws
  func resetBookProgress(accessToken: String, bookId: String) async throws
  func updatePersonalRating(accessToken: String, bookId: String, rating: Int) async throws
    -> GrimmoryPersonalRatingResponseDto
  func resetPersonalRating(accessToken: String, bookId: String) async throws
    -> GrimmoryPersonalRatingResponseDto?
  func getReadingSessionsForBook(accessToken: String, bookId: String, pageSize: Int) async throws
    -> [GrimmoryReadingSessionDto]
  func createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest)
    async throws
  func getBookNotesV2(accessToken: String, bookId: String) async throws -> [GrimmoryBookNoteV2Dto]
  func getNotebookEntriesExport(accessToken: String, types: [String], search: String?, sort: String)
    async throws -> [GrimmoryNotebookEntryDto]
  func createBookNoteV2(
    accessToken: String, bookId: String, cfi: String, noteContent: String, chapterTitle: String,
    selectedText: String?, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto
  func updateBookNoteV2(
    accessToken: String, noteId: String, noteContent: String, chapterTitle: String, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto
  func deleteBookNoteV2(accessToken: String, noteId: String) async throws
  func downloadBookContent(accessToken: String, bookId: String, destination: URL, bookType: String?)
    async throws
  func downloadBookCover(accessToken: String, bookId: String, coverUrl: String?) async throws
    -> Data
  func bookContentUrl(bookId: String, bookType: String?) -> String
  func bookCoverUrl(bookId: String) -> String
  var shelves: any GrimmoryShelvesApi { get throws }
  var magicShelves: any GrimmoryMagicShelvesApi { get throws }
}
extension GrimmoryApi {
  public func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    throw GrimmoryError("Refreshing Grimmory sessions is not implemented.")
  }
  public func getBookEntries(accessToken: String, libraryId: String) async throws
    -> [GrimmoryBookCatalogEntry]
  {
    try await getBooks(accessToken: accessToken, libraryId: libraryId).map {
      GrimmoryBookCatalogEntry(item: $0, progress: nil)
    }
  }
  public func getAllBookEntries(accessToken: String) async throws -> [GrimmoryBookCatalogEntry] {
    throw GrimmoryError("Fetching Grimmory books with progress is not implemented.")
  }
  public func getBookEntry(accessToken: String, bookId: String) async throws
    -> GrimmoryBookCatalogEntry?
  { throw GrimmoryError("Fetching a Grimmory book with progress is not implemented.") }
  public func getBookDescription(accessToken: String, bookId: String) async throws -> String? {
    throw GrimmoryError("Fetching a Grimmory book's description is not implemented.")
  }
  public func updateEpubProgress(accessToken: String, progress: GrimmoryEpubProgressUpdate)
    async throws
  {
    try await updateProgress(accessToken: accessToken, progress: progress.toGenericProgressUpdate())
  }
  public func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws {
    throw GrimmoryError("Updating Grimmory progress is not implemented.")
  }
  public func resetBookProgress(accessToken: String, bookId: String) async throws {
    throw GrimmoryError("Resetting Grimmory progress is not implemented.")
  }
  public func updatePersonalRating(accessToken: String, bookId: String, rating: Int) async throws
    -> GrimmoryPersonalRatingResponseDto
  { throw GrimmoryError("Updating Grimmory rating is not implemented.") }
  public func resetPersonalRating(accessToken: String, bookId: String) async throws
    -> GrimmoryPersonalRatingResponseDto?
  { throw GrimmoryError("Resetting Grimmory rating is not implemented.") }
  public func getReadingSessionsForBook(accessToken: String, bookId: String, pageSize: Int)
    async throws -> [GrimmoryReadingSessionDto]
  { throw GrimmoryError("Fetching Grimmory reading sessions is not implemented.") }
  public func createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest)
    async throws
  { throw GrimmoryError("Creating Grimmory reading sessions is not implemented.") }
  public func getBookNotesV2(accessToken: String, bookId: String) async throws
    -> [GrimmoryBookNoteV2Dto]
  { throw GrimmoryError("Fetching Grimmory book notes is not implemented.") }
  public func getNotebookEntriesExport(
    accessToken: String, types: [String], search: String?, sort: String
  ) async throws -> [GrimmoryNotebookEntryDto] {
    throw GrimmoryError("Fetching Grimmory notebook entries is not implemented.")
  }
  public func createBookNoteV2(
    accessToken: String, bookId: String, cfi: String, noteContent: String, chapterTitle: String,
    selectedText: String?, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto {
    throw GrimmoryError("Creating Grimmory book notes is not implemented.")
  }
  public func updateBookNoteV2(
    accessToken: String, noteId: String, noteContent: String, chapterTitle: String, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto {
    throw GrimmoryError("Updating Grimmory book notes is not implemented.")
  }
  public func deleteBookNoteV2(accessToken: String, noteId: String) async throws {
    throw GrimmoryError("Deleting Grimmory book notes is not implemented.")
  }
  public func downloadBookContent(
    accessToken: String, bookId: String, destination: URL, bookType: String?
  ) async throws { throw GrimmoryError("Downloading Grimmory book content is not implemented.") }
  public func downloadBookCover(accessToken: String, bookId: String, coverUrl: String?) async throws
    -> Data
  { throw GrimmoryError("Downloading Grimmory book covers is not implemented.") }
  public var shelves: any GrimmoryShelvesApi {
    get throws { throw GrimmoryError("Grimmory shelves are not implemented.") }
  }
  public var magicShelves: any GrimmoryMagicShelvesApi {
    get throws { throw GrimmoryError("Grimmory magic shelves are not implemented.") }
  }
  // Extra marker separates default-argument overloads from protocol requirements.
  public func getReadingSessionsForBook(
    accessToken: String, bookId: String, pageSize: Int = 100, _defaults: Void = ()
  ) async throws -> [GrimmoryReadingSessionDto] {
    try await getReadingSessionsForBook(
      accessToken: accessToken, bookId: bookId, pageSize: pageSize)
  }
  public func getNotebookEntriesExport(
    accessToken: String, types: [String] = [], search: String? = nil, sort: String = "desc",
    _defaults: Void = ()
  ) async throws -> [GrimmoryNotebookEntryDto] {
    try await getNotebookEntriesExport(
      accessToken: accessToken, types: types, search: search, sort: sort)
  }
  public func createBookNoteV2(
    accessToken: String, bookId: String, cfi: String, noteContent: String, chapterTitle: String,
    selectedText: String? = nil, color: String? = nil, _defaults: Void = ()
  ) async throws -> GrimmoryBookNoteV2Dto {
    try await createBookNoteV2(
      accessToken: accessToken, bookId: bookId, cfi: cfi, noteContent: noteContent,
      chapterTitle: chapterTitle, selectedText: selectedText, color: color)
  }
  public func updateBookNoteV2(
    accessToken: String, noteId: String, noteContent: String, chapterTitle: String,
    color: String? = nil, _defaults: Void = ()
  ) async throws -> GrimmoryBookNoteV2Dto {
    try await updateBookNoteV2(
      accessToken: accessToken, noteId: noteId, noteContent: noteContent,
      chapterTitle: chapterTitle, color: color)
  }
  public func downloadBookContent(
    accessToken: String, bookId: String, destination: URL, bookType: String? = nil,
    _defaults: Void = ()
  ) async throws {
    try await downloadBookContent(
      accessToken: accessToken, bookId: bookId, destination: destination, bookType: bookType)
  }
  public func downloadBookCover(
    accessToken: String, bookId: String, coverUrl: String? = nil, _defaults: Void = ()
  ) async throws -> Data {
    try await downloadBookCover(accessToken: accessToken, bookId: bookId, coverUrl: coverUrl)
  }
  public func bookContentUrl(bookId: String) -> String {
    bookContentUrl(bookId: bookId, bookType: nil)
  }
}

public struct GrimmoryError: Error, LocalizedError, CustomStringConvertible {
  public let message: String
  public init(_ message: String) { self.message = message }
  public var description: String { message }
  public var errorDescription: String? { message }
}
public struct GrimmoryArgumentError: Error, LocalizedError {
  public let message: String
  public init(_ message: String) { self.message = message }
  public var errorDescription: String? { message }
}
public struct GrimmoryUnauthorizedException: Error, LocalizedError {
  public init() {}
  public var errorDescription: String? { "Grimmory access token expired." }
}
// All stored state is immutable. No actor is needed for this client (unlike Kavita's API key).
public struct KtorGrimmoryApi: GrimmoryApi {
  let transport: GrimmoryTransport
  public let shelves: any GrimmoryShelvesApi
  public let magicShelves: any GrimmoryMagicShelvesApi
  public init(httpClient: URLSession, baseUrl: String) {
    transport = GrimmoryTransport(session: httpClient, baseUrl: grimmoryTrimSlashes(baseUrl))
    shelves = KtorGrimmoryShelvesApi(httpClient: httpClient, baseUrl: baseUrl)
    magicShelves = KtorGrimmoryMagicShelvesApi(httpClient: httpClient, baseUrl: baseUrl)
  }
  public func login(username: String, password: String) async throws -> GrimmorySession {
    let body = try await transport.send(
      "/api/v1/auth/login", method: "POST",
      body: GrimmoryLoginRequestDto(username: username, password: password), authenticated: false)
    return try GrimmoryJSON.parse(body).toLoginSession()
  }
  public func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    let body = try await transport.send(
      "/api/v1/auth/refresh", method: "POST",
      body: GrimmoryRefreshTokenRequestDto(refreshToken: refreshToken), authenticated: false)
    return try GrimmoryJSON.parse(body).toLoginSession()
  }
  public func getLibraries(accessToken: String) async throws -> [Library] {
    let values: [GrimmoryLibraryDto] = try await transport.json(
      "/api/v1/libraries", token: accessToken)
    return values.compactMap { $0.toDomain() }
  }
  public func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] {
    try await getBookEntries(accessToken: accessToken, libraryId: libraryId).map(\.item)
  }
  public func getBookEntries(accessToken: String, libraryId: String) async throws
    -> [GrimmoryBookCatalogEntry]
  {
    let values: [GrimmoryBookDto] = try await transport.json(
      "/api/v1/libraries/\(libraryId)/book", token: accessToken)
    return values.compactMap { $0.toCatalogEntry(baseUrl: transport.baseUrl) }
  }
  public func getAllBookEntries(accessToken: String) async throws -> [GrimmoryBookCatalogEntry] {
    let values: [GrimmoryBookDto] = try await transport.json(
      "/api/v1/books", token: accessToken,
      query: [("withDescription", "true"), ("stripForListView", "true")])
    return values.compactMap { $0.toCatalogEntry(baseUrl: transport.baseUrl) }
  }
  public func getBookEntry(accessToken: String, bookId: String) async throws
    -> GrimmoryBookCatalogEntry?
  {
    let value: GrimmoryBookDto = try await transport.json(
      "/api/v1/books/\(bookId)", token: accessToken, query: [("withDescription", "false")])
    return value.toCatalogEntry(baseUrl: transport.baseUrl)
  }
  public func getBookDescription(accessToken: String, bookId: String) async throws -> String? {
    let value: GrimmoryBookDto = try await transport.json(
      "/api/v1/books/\(bookId)", token: accessToken, query: [("withDescription", "true")])
    return nonblank(value.metadata?.description)
  }
  public func bookContentUrl(bookId: String, bookType: String?) -> String {
    transport.baseUrl + "/api/v1/books/\(bookId)/content"
      + (nonblank(bookType).map { "?bookType=" + $0 } ?? "")
  }
  public func bookCoverUrl(bookId: String) -> String {
    grimmoryBookCoverUrl(baseUrl: transport.baseUrl, bookId: bookId)
  }
  public func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws {
    try await transport.send(
      "/api/v1/books/progress", method: "POST", token: accessToken, body: progress.toRequestDto())
  }
  public func resetBookProgress(accessToken: String, bookId: String) async throws {
    guard let id = grimmoryLongOrNull(bookId) else {
      throw GrimmoryError("Grimmory bookId must be numeric: \(bookId)")
    }
    try await transport.send(
      "/api/v1/books/reset-progress?type=BOOKLORE", method: "POST", token: accessToken, body: [id])
  }
  public func updatePersonalRating(accessToken: String, bookId: String, rating: Int) async throws
    -> GrimmoryPersonalRatingResponseDto
  {
    let id = try numericBookId(bookId)
    let values: [GrimmoryPersonalRatingResponseDto] = try await transport.json(
      "/api/v1/books/personal-rating", method: "PUT", token: accessToken,
      body: GrimmoryPersonalRatingRequestDto(ids: [id], rating: clamped(rating, 1, 10)))
    return values.first ?? GrimmoryPersonalRatingResponseDto(bookId: id, personalRating: rating)
  }
  public func resetPersonalRating(accessToken: String, bookId: String) async throws
    -> GrimmoryPersonalRatingResponseDto?
  {
    let values: [GrimmoryPersonalRatingResponseDto] = try await transport.json(
      "/api/v1/books/reset-personal-rating", method: "POST", token: accessToken,
      body: [numericBookId(bookId)])
    return values.first
  }
  public func getReadingSessionsForBook(accessToken: String, bookId: String, pageSize: Int)
    async throws -> [GrimmoryReadingSessionDto]
  {
    let size = clamped(pageSize, 1, 100)
    var result: [GrimmoryReadingSessionDto] = []
    var seen = ModelStringSet()
    var page = 0
    while page < 1000 {
      let body = try await transport.send(
        "/api/v1/reading-sessions/book/\(bookId)", token: accessToken,
        query: [("page", String(page)), ("size", String(size))])
      let tree = try GrimmoryJSON.parse(body)
      let content: [GrimmoryReadingSessionDto]
      let total: Int?
      let last: Bool?
      if tree.elements != nil {
        content = try grimmoryDecode([GrimmoryReadingSessionDto].self, from: body)
        total = nil
        last = true
      } else {
        let decoded = try grimmoryDecode(GrimmoryReadingSessionPageDto.self, from: body)
        content = decoded.content ?? []
        total = decoded.totalPages
        last = decoded.last
      }
      let fingerprint = content.map { s in
        [
          s.id.map(String.init), s.bookId.map(String.init), s.startTime, s.startTimeSnake,
          s.endTime, s.endTimeSnake, s.durationSeconds.map(String.init),
          s.durationSecondsSnake.map(String.init), s.durationMillis.map(String.init),
        ].map { $0 ?? "null" }.joined(separator: ":")
      }.joined(separator: "|")
      if !seen.insert(fingerprint) { break }
      result += content
      page += 1
      if last == true { break }
      if let total {
        if page >= total { break }
      } else if content.count < size || page >= 10 {
        break
      }
    }
    return result
  }
  public func createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest)
    async throws
  {
    try await transport.send(
      "/api/v1/reading-sessions", method: "POST", token: accessToken, body: session.toRequestDto())
  }
  public func getBookNotesV2(accessToken: String, bookId: String) async throws
    -> [GrimmoryBookNoteV2Dto]
  {
    try await transport.json("/api/v2/book-notes/book/\(bookId)", token: accessToken)
  }
  public func getNotebookEntriesExport(
    accessToken: String, types: [String], search: String?, sort: String
  ) async throws -> [GrimmoryNotebookEntryDto] {
    try await transport.json(
      "/api/v1/notebook/export", token: accessToken,
      query: types.map { ("types", $0) } + (search.map { [("search", $0)] } ?? []) + [
        ("sort", sort)
      ])
  }
  public func createBookNoteV2(
    accessToken: String, bookId: String, cfi: String, noteContent: String, chapterTitle: String,
    selectedText: String?, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto {
    try await transport.json(
      "/api/v2/book-notes", method: "POST", token: accessToken,
      body: GrimmoryCreateBookNoteV2RequestDto(
        bookId: numericBookId(bookId), cfi: cfi, selectedText: selectedText,
        noteContent: noteContent, color: color, chapterTitle: chapterTitle))
  }
  public func updateBookNoteV2(
    accessToken: String, noteId: String, noteContent: String, chapterTitle: String, color: String?
  ) async throws -> GrimmoryBookNoteV2Dto {
    try await transport.json(
      "/api/v2/book-notes/\(noteId)", method: "PUT", token: accessToken,
      body: GrimmoryUpdateBookNoteV2RequestDto(
        noteContent: noteContent, color: color, chapterTitle: chapterTitle))
  }
  public func deleteBookNoteV2(accessToken: String, noteId: String) async throws {
    try await transport.send("/api/v2/book-notes/\(noteId)", method: "DELETE", token: accessToken)
  }
  public func downloadBookContent(
    accessToken: String, bookId: String, destination: URL, bookType: String?
  ) async throws {
    let request = try transport.request(
      bookContentUrl(bookId: bookId, bookType: bookType), token: accessToken, absolute: true)
    try await transport.stream(request) { bytes in try await writeBody(bytes, to: destination) }
  }
  public func downloadBookCover(accessToken: String, bookId: String, coverUrl: String?) async throws
    -> Data
  {
    var url = bookCoverUrl(bookId: bookId)
    if let requested = nonblank(coverUrl), let parsed = URLComponents(string: requested),
      let server = URLComponents(string: transport.baseUrl),
      parsed.scheme?.lowercased() == server.scheme?.lowercased(),
      parsed.host?.lowercased() == server.host?.lowercased(),
      (parsed.port ?? (parsed.scheme?.lowercased() == "https" ? 443 : 80))
        == (server.port ?? (server.scheme?.lowercased() == "https" ? 443 : 80))
    {
      url = requested
    }
    return try await transport.send(url, query: [("token", accessToken)], absolute: true)
  }
}
private func numericBookId(_ value: String) throws -> Int64 {
  guard let id = grimmoryLongOrNull(value) else {
    throw GrimmoryArgumentError("Invalid Long: \(value)")
  }
  return id
}
extension GrimmoryReadingSessionRequest {
  func toRequestDto() -> GrimmoryReadingSessionRequestDto {
    GrimmoryReadingSessionRequestDto(
      bookId: bookId, bookType: bookType, startTime: startTime, endTime: endTime,
      durationSeconds: durationSeconds, durationFormatted: durationFormatted,
      startProgress: startProgress, endProgress: endProgress, progressDelta: progressDelta,
      startLocation: startLocation, endLocation: endLocation)
  }
}

struct GrimmoryTransport: Sendable {
  let session: URLSession
  let baseUrl: String
  func request(
    _ path: String, method: String = "GET", token: String? = nil, query: [(String, String)] = [],
    body: (any GrimmoryWireValue)? = nil, absolute: Bool = false
  ) throws -> URLRequest {
    guard var parts = URLComponents(string: absolute ? path : baseUrl + path) else {
      throw URLError(.badURL)
    }
    if !query.isEmpty {
      let allowed = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
      let encoded = query.map {
        ($0.0.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0.0) + "="
          + ($0.1.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0.1)
      }.joined(separator: "&")
      parts.percentEncodedQuery =
        parts.percentEncodedQuery.map { $0.isEmpty ? encoded : $0 + "&" + encoded } ?? encoded
    }
    guard let url = parts.url else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = method
    // Preserve the injected client's socket timeout; Grimmory has no per-request override.
    request.timeoutInterval = session.configuration.timeoutIntervalForRequest
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    if let body {
      request.httpBody = Data(try body.grimmoryWireJSON().utf8)
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    return request
  }
  func stream<T: Sendable>(
    _ request: URLRequest, authenticated: Bool = true,
    consume: @Sendable (URLSession.AsyncBytes) async throws -> T
  ) async throws -> T {
    let (bytes, response) = try await session.bytes(for: request)
    defer { bytes.task.cancel() }
    return try await withTaskCancellationHandler {
      try Task.checkCancellation()
      guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
      if authenticated && response.statusCode == 401 { throw GrimmoryUnauthorizedException() }
      if !(200..<300).contains(response.statusCode) {
        var data = Data()
        for try await byte in bytes { data.append(byte) }
        throw GrimmoryError(grimmoryErrorMessage(data, status: response.statusCode))
      }
      return try await consume(bytes)
    } onCancel: {
      bytes.task.cancel()
    }
  }
  @discardableResult func send(
    _ path: String, method: String = "GET", token: String? = nil, query: [(String, String)] = [],
    body: (any GrimmoryWireValue)? = nil, absolute: Bool = false, authenticated: Bool = true
  ) async throws -> Data {
    let request = try request(
      path, method: method, token: token, query: query, body: body, absolute: absolute)
    let (data, response) = try await session.data(for: request)
    try Task.checkCancellation()
    guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    if authenticated && response.statusCode == 401 { throw GrimmoryUnauthorizedException() }
    if !(200..<300).contains(response.statusCode) {
      throw GrimmoryError(grimmoryErrorMessage(data, status: response.statusCode))
    }
    return data
  }
  func json<T: Decodable>(
    _ path: String, method: String = "GET", token: String? = nil, query: [(String, String)] = [],
    body: (any GrimmoryWireValue)? = nil
  ) async throws -> T {
    try grimmoryDecode(
      T.self, from: await send(path, method: method, token: token, query: query, body: body))
  }
}
private func grimmoryErrorMessage(_ data: Data, status: Int) -> String {
  let description = grimmoryStatusDescription(status)
  if let dto = try? grimmoryDecode(GrimmoryApiErrorDto.self, from: data) {
    return dto.toUserMessage(statusDescription: description)
  }
  return nonblank(String(decoding: data, as: UTF8.self)) ?? description
}
private func grimmoryStatusDescription(_ code: Int) -> String {
  // Ktor uses the HTTP reason phrase, unlike Foundation's localized lowercase description.
  [
    400: "Bad Request", 401: "Unauthorized", 402: "Payment Required", 403: "Forbidden",
    404: "Not Found", 405: "Method Not Allowed",
    406: "Not Acceptable", 407: "Proxy Authentication Required", 408: "Request Timeout",
    409: "Conflict", 410: "Gone", 411: "Length Required",
    412: "Precondition Failed", 413: "Payload Too Large", 414: "Request-URI Too Long",
    415: "Unsupported Media Type", 416: "Requested Range Not Satisfiable",
    417: "Expectation Failed", 422: "Unprocessable Entity", 423: "Locked", 424: "Failed Dependency",
    426: "Upgrade Required", 429: "Too Many Requests",
    431: "Request Header Fields Too Large", 500: "Internal Server Error", 501: "Not Implemented",
    502: "Bad Gateway", 503: "Service Unavailable",
    504: "Gateway Timeout", 505: "HTTP Version Not Supported", 506: "Variant Also Negotiates",
    507: "Insufficient Storage",
  ][code] ?? "Unknown Status Code"
}
