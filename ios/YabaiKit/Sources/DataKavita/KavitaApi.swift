import CoreModel
import CoreNetwork
// Port of KavitaApi.kt.
import Foundation

public struct KavitaSession: Hashable, Sendable, ModelCopying {
  public var `accessToken`: String
  public var `refreshToken`: String?
  public var `apiKey`: String?
  public init(accessToken: String, refreshToken: String?, apiKey: String?) {
    self.`accessToken` = `accessToken`
    self.`refreshToken` = `refreshToken`
    self.`apiKey` = `apiKey`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`accessToken`) == textKey(rhs.`accessToken`)
      && lhs.`refreshToken`.map(textKey) == rhs.`refreshToken`.map(textKey)
      && lhs.`apiKey`.map(textKey) == rhs.`apiKey`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`accessToken`))
    hasher.combine(self.`refreshToken`.map(textKey))
    hasher.combine(self.`apiKey`.map(textKey))
  }
}

public struct KavitaSeriesEntry: Hashable, Sendable, ModelCopying {
  public var `id`: String
  public var `libraryId`: String
  public var `title`: String
  public var `format`: FormatType
  public var `pages`: Int?
  public var `addedAtEpochMillis`: Int64?
  public var `lastChapterAddedAtEpochMillis`: Int64?
  public var `coverUrl`: String?
  public var `writers`: [String]
  public var `pencillers`: [String]
  public var `publishers`: [String]
  public var `genres`: [String]
  public var `tags`: [String]
  public var `languages`: [String]
  public var `pagesRead`: Int?
  public var `latestReadDate`: String?
  public init(
    id: String, libraryId: String, title: String, format: FormatType, pages: Int? = nil,
    addedAtEpochMillis: Int64?, lastChapterAddedAtEpochMillis: Int64? = nil, coverUrl: String?,
    writers: [String] = [], pencillers: [String] = [], publishers: [String] = [],
    genres: [String] = [], tags: [String] = [], languages: [String] = [], pagesRead: Int? = nil,
    latestReadDate: String? = nil
  ) {
    self.`id` = `id`
    self.`libraryId` = `libraryId`
    self.`title` = `title`
    self.`format` = `format`
    self.`pages` = `pages`
    self.`addedAtEpochMillis` = `addedAtEpochMillis`
    self.`lastChapterAddedAtEpochMillis` = `lastChapterAddedAtEpochMillis`
    self.`coverUrl` = `coverUrl`
    self.`writers` = `writers`
    self.`pencillers` = `pencillers`
    self.`publishers` = `publishers`
    self.`genres` = `genres`
    self.`tags` = `tags`
    self.`languages` = `languages`
    self.`pagesRead` = `pagesRead`
    self.`latestReadDate` = `latestReadDate`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`id`) == textKey(rhs.`id`)
      && textKey(lhs.`libraryId`) == textKey(rhs.`libraryId`)
      && textKey(lhs.`title`) == textKey(rhs.`title`)
      && lhs.`format` == rhs.`format`
      && lhs.`pages` == rhs.`pages`
      && lhs.`addedAtEpochMillis` == rhs.`addedAtEpochMillis`
      && lhs.`lastChapterAddedAtEpochMillis` == rhs.`lastChapterAddedAtEpochMillis`
      && lhs.`coverUrl`.map(textKey) == rhs.`coverUrl`.map(textKey)
      && lhs.`writers`.map(textKey) == rhs.`writers`.map(textKey)
      && lhs.`pencillers`.map(textKey) == rhs.`pencillers`.map(textKey)
      && lhs.`publishers`.map(textKey) == rhs.`publishers`.map(textKey)
      && lhs.`genres`.map(textKey) == rhs.`genres`.map(textKey)
      && lhs.`tags`.map(textKey) == rhs.`tags`.map(textKey)
      && lhs.`languages`.map(textKey) == rhs.`languages`.map(textKey)
      && lhs.`pagesRead` == rhs.`pagesRead`
      && lhs.`latestReadDate`.map(textKey) == rhs.`latestReadDate`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`id`))
    hasher.combine(textKey(self.`libraryId`))
    hasher.combine(textKey(self.`title`))
    hasher.combine(self.`format`)
    hasher.combine(self.`pages`)
    hasher.combine(self.`addedAtEpochMillis`)
    hasher.combine(self.`lastChapterAddedAtEpochMillis`)
    hasher.combine(self.`coverUrl`.map(textKey))
    hasher.combine(self.`writers`.map(textKey))
    hasher.combine(self.`pencillers`.map(textKey))
    hasher.combine(self.`publishers`.map(textKey))
    hasher.combine(self.`genres`.map(textKey))
    hasher.combine(self.`tags`.map(textKey))
    hasher.combine(self.`languages`.map(textKey))
    hasher.combine(self.`pagesRead`)
    hasher.combine(self.`latestReadDate`.map(textKey))
  }
}

public struct KavitaSeriesUpdateEntry: Hashable, Sendable, ModelCopying {
  public var `seriesId`: String
  public var `libraryId`: String?
  public var `createdAtEpochMillis`: Int64?
  public var `chapterId`: String?
  public var `volumeId`: String?
  public var `count`: Int?
  public init(
    seriesId: String, libraryId: String?, createdAtEpochMillis: Int64?, chapterId: String?,
    volumeId: String?, count: Int?
  ) {
    self.`seriesId` = `seriesId`
    self.`libraryId` = `libraryId`
    self.`createdAtEpochMillis` = `createdAtEpochMillis`
    self.`chapterId` = `chapterId`
    self.`volumeId` = `volumeId`
    self.`count` = `count`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`seriesId`) == textKey(rhs.`seriesId`)
      && lhs.`libraryId`.map(textKey) == rhs.`libraryId`.map(textKey)
      && lhs.`createdAtEpochMillis` == rhs.`createdAtEpochMillis`
      && lhs.`chapterId`.map(textKey) == rhs.`chapterId`.map(textKey)
      && lhs.`volumeId`.map(textKey) == rhs.`volumeId`.map(textKey)
      && lhs.`count` == rhs.`count`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`seriesId`))
    hasher.combine(self.`libraryId`.map(textKey))
    hasher.combine(self.`createdAtEpochMillis`)
    hasher.combine(self.`chapterId`.map(textKey))
    hasher.combine(self.`volumeId`.map(textKey))
    hasher.combine(self.`count`)
  }
}

public struct KavitaChapterCatalogEntry: Hashable, Sendable, ModelCopying {
  public var `item`: ReadableItem
  public var `progress`: ReadingProgress?
  public var `isExplicitUnreadReset`: Bool
  public init(item: ReadableItem, progress: ReadingProgress?, isExplicitUnreadReset: Bool = false) {
    self.`item` = `item`
    self.`progress` = `progress`
    self.`isExplicitUnreadReset` = `isExplicitUnreadReset`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`item` == rhs.`item`
      && lhs.`progress` == rhs.`progress`
      && lhs.`isExplicitUnreadReset` == rhs.`isExplicitUnreadReset`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`item`)
    hasher.combine(self.`progress`)
    hasher.combine(self.`isExplicitUnreadReset`)
  }
}

public struct KavitaProgressUpdate: Hashable, Sendable, ModelCopying {
  public var `libraryId`: Int
  public var `seriesId`: Int
  public var `volumeId`: Int
  public var `chapterId`: Int
  public var `pageNum`: Int
  public var `updatedAtEpochMillis`: Int64
  public init(
    libraryId: Int, seriesId: Int, volumeId: Int, chapterId: Int, pageNum: Int,
    updatedAtEpochMillis: Int64
  ) {
    self.`libraryId` = `libraryId`
    self.`seriesId` = `seriesId`
    self.`volumeId` = `volumeId`
    self.`chapterId` = `chapterId`
    self.`pageNum` = `pageNum`
    self.`updatedAtEpochMillis` = `updatedAtEpochMillis`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`libraryId` == rhs.`libraryId`
      && lhs.`seriesId` == rhs.`seriesId`
      && lhs.`volumeId` == rhs.`volumeId`
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`pageNum` == rhs.`pageNum`
      && lhs.`updatedAtEpochMillis` == rhs.`updatedAtEpochMillis`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`volumeId`)
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`pageNum`)
    hasher.combine(self.`updatedAtEpochMillis`)
  }
}

public let KAVITA_ACCESS_TOKEN_REJECTED_MESSAGE = "Kavita access token was rejected."
public let KAVITA_LOGIN_REJECTED_MESSAGE = "Kavita login was rejected. Check username and password."
public let KAVITA_REFRESH_TOKEN_REJECTED_MESSAGE =
  "Kavita refresh token was rejected. Sign in to Kavita again."
public let KAVITA_REFRESH_TOKEN_MISSING_MESSAGE =
  "Kavita saved session has no refresh token. Sign in to Kavita again."
public let KAVITA_API_KEY_REJECTED_MESSAGE =
  "Kavita turned down the saved API key. Sign in to Kavita again."
public struct KavitaUnauthorizedException: RemoteAuthorizationFailure, LocalizedError, Equatable {
  public let message: String
  public init(_ message: String = KAVITA_ACCESS_TOKEN_REJECTED_MESSAGE) { self.message = message }
  public var errorDescription: String? { message }
}
public struct KavitaError: Error, LocalizedError, Equatable {
  public let message: String
  public init(_ message: String) { self.message = message }
  public var errorDescription: String? { message }
}
public protocol KavitaApi: Sendable {
  func login(username: String, password: String) async throws -> KavitaSession
  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  func loginWithApiKey(apiKey: String) async throws -> KavitaSession
  func getLibraries(accessToken: String) async throws -> [Library]
  func getCurrentUserId(accessToken: String) async throws -> Int?
  func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry]
  func getRecentlyUpdatedSeries(accessToken: String) async throws -> [KavitaSeriesUpdateEntry]
  var lists: any KavitaListsApi { get throws }
  func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto
  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  func getChapterDetailPlus(accessToken: String, chapterId: Int) async throws
    -> KavitaChapterDetailPlusDto
  func getSeriesSummary(accessToken: String, seriesId: String) async throws -> String?
  func getSeriesMetadata(accessToken: String, seriesId: String) async throws
    -> KavitaSeriesMetadata?
  func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws
  func updateChapterRating(accessToken: String, seriesId: Int, chapterId: Int, rating: Float)
    async throws
  func updateChapterReview(accessToken: String, seriesId: Int, chapterId: Int, body: String?)
    async throws -> KavitaUserReviewDto
  func deleteChapterReview(accessToken: String, chapterId: Int) async throws
  func getAllReviews(accessToken: String, userId: Int?) async throws -> [KavitaUserReviewDto]
  func getReadingHistory(accessToken: String, libraryId: Int) async throws
    -> [KavitaReadingHistoryItemDto]
  func downloadPageImage(accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?)
    async throws -> Data
  func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data
  func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws -> Data
  func chapterSize(accessToken: String, chapterId: String, apiKey: String?) async throws -> Int64?
  func downloadChapter(accessToken: String, chapterId: String, apiKey: String?, destination: URL)
    async throws
}
extension KavitaApi {
  public func chapterSize(accessToken: String, chapterId: String, apiKey: String?) async throws -> Int64? {
    nil
  }

  public func refreshSession(
    refreshToken: String, accessToken: String? = nil, apiKey: String? = nil, _defaults: Void = ()
  ) async throws -> KavitaSession {
    try await refreshSession(refreshToken: refreshToken, accessToken: accessToken, apiKey: apiKey)
  }
  public func getSeries(accessToken: String) async throws -> [KavitaSeriesEntry] {
    try await getSeries(accessToken: accessToken, apiKey: nil)
  }
  public func getChapterInfo(accessToken: String, chapterId: String) async throws
    -> KavitaChapterInfoDto
  {
    try await getChapterInfo(
      accessToken: accessToken, chapterId: chapterId, includeDimensions: false)
  }
  public func getAllReviews(accessToken: String) async throws -> [KavitaUserReviewDto] {
    try await getAllReviews(accessToken: accessToken, userId: nil)
  }
  public func loginWithApiKey(apiKey: String) async throws -> KavitaSession {
    throw KavitaUnauthorizedException(KAVITA_API_KEY_REJECTED_MESSAGE)
  }
  public func getCurrentUserId(accessToken: String) async throws -> Int? {
    throw KavitaError("Fetching the current Kavita user is not implemented.")
  }
  public func getRecentlyUpdatedSeries(accessToken: String) async throws
    -> [KavitaSeriesUpdateEntry]
  { [] }
  public var lists: any KavitaListsApi {
    get throws { throw KavitaError("Kavita lists are not implemented.") }
  }
  public func getChapterDetailPlus(accessToken: String, chapterId: Int) async throws
    -> KavitaChapterDetailPlusDto
  { throw KavitaError("Fetching Kavita chapter details is not implemented.") }
  public func getSeriesSummary(accessToken: String, seriesId: String) async throws -> String? {
    throw KavitaError("Fetching a Kavita series summary is not implemented.")
  }
  public func getSeriesMetadata(accessToken: String, seriesId: String) async throws
    -> KavitaSeriesMetadata?
  { nil }
  public func updateChapterRating(accessToken: String, seriesId: Int, chapterId: Int, rating: Float)
    async throws
  { throw KavitaError("Updating Kavita chapter ratings is not implemented.") }
  public func updateChapterReview(accessToken: String, seriesId: Int, chapterId: Int, body: String?)
    async throws -> KavitaUserReviewDto
  { throw KavitaError("Updating Kavita chapter reviews is not implemented.") }
  public func deleteChapterReview(accessToken: String, chapterId: Int) async throws {
    throw KavitaError("Deleting Kavita chapter reviews is not implemented.")
  }
  public func getAllReviews(accessToken: String, userId: Int?) async throws -> [KavitaUserReviewDto]
  { throw KavitaError("Fetching Kavita reviews is not implemented.") }
  public func getReadingHistory(accessToken: String, libraryId: Int) async throws
    -> [KavitaReadingHistoryItemDto]
  { throw KavitaError("Fetching Kavita reading history is not implemented.") }
}

public actor KtorKavitaApi: KavitaApi {
  private let transport: KavitaTransport
  private var activeApiKey: String?
  public nonisolated let lists: any KavitaListsApi
  public init(httpClient: URLSession, baseUrl: String) {
    self.init(httpClient: httpClient, baseUrl: baseUrl, readerDeadline: KavitaRequestDeadline())
  }
  init(httpClient: URLSession, baseUrl: String, readerDeadline: KavitaRequestDeadline) {
    transport = KavitaTransport(
      session: httpClient, baseUrl: kavitaBaseURL(baseUrl), readerDeadline: readerDeadline)
    lists = KtorKavitaListsApi(httpClient: httpClient, baseUrl: baseUrl)
  }
  public func login(username: String, password: String) async throws -> KavitaSession {
    let user: KavitaUserDto = try await transport.json(
      "/api/Account/login", method: "POST",
      body: KavitaLoginRequestDto(username: username, password: password),
      unauthorized: KAVITA_LOGIN_REJECTED_MESSAGE)
    let session = try user.toSession()
    activeApiKey = session.apiKey
    return session
  }
  public func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?)
    async throws -> KavitaSession
  {
    let dto: KavitaTokenRequestDto = try await transport.json(
      "/api/Account/refresh-token", method: "POST",
      body: KavitaTokenRequestDto(token: accessToken, refreshToken: refreshToken),
      unauthorized: KAVITA_REFRESH_TOKEN_REJECTED_MESSAGE)
    let session = try dto.toSession(apiKey: apiKey ?? activeApiKey)
    activeApiKey = session.apiKey
    return session
  }
  public func loginWithApiKey(apiKey: String) async throws -> KavitaSession {
    let dto: KavitaUserDto = try await transport.json(
      "/api/Plugin/authenticate", method: "POST",
      query: [("apiKey", apiKey), ("pluginName", "yabai")],
      unauthorized: KAVITA_API_KEY_REJECTED_MESSAGE)
    var session = try dto.toSession()
    session.apiKey = session.apiKey ?? apiKey
    activeApiKey = session.apiKey
    return session
  }
  public func getLibraries(accessToken: String) async throws -> [Library] {
    let dtos: [KavitaLibraryDto] = try await transport.json(
      "/api/Library/libraries", token: accessToken)
    return dtos.compactMap { $0.toDomain() }
  }
  public func getCurrentUserId(accessToken: String) async throws -> Int? {
    let dto: KavitaUserDto = try await transport.json("/api/Account", token: accessToken)
    return dto.id
  }
  public func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry] {
    let key = nonblank(apiKey) ?? activeApiKey
    if nonblank(key) != nil { activeApiKey = key }
    let dtos: [KavitaSeriesDto] = try await transport.json(
      "/api/Series/all-v2", method: "POST", token: accessToken,
      query: [("PageNumber", "0"), ("PageSize", "10000"), ("context", "1")],
      body: KavitaFilterV2Dto())
    return dtos.compactMap { $0.toEntry(baseUrl: transport.baseUrl, apiKey: key) }
  }
  public func getRecentlyUpdatedSeries(accessToken: String) async throws
    -> [KavitaSeriesUpdateEntry]
  {
    let dtos: [KavitaGroupedSeriesDto] = try await transport.json(
      "/api/Series/recently-updated-series", method: "POST", token: accessToken,
      query: [("PageNumber", "0"), ("PageSize", "10000")])
    return dtos.compactMap { $0.toUpdateEntry() }
  }
  public func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  {
    let detail: KavitaSeriesDetailDto = try await transport.json(
      "/api/Series/series-detail", token: accessToken, query: [("seriesId", series.id)])
    let extra = try await detail.resolveSupplementalChapterInfo(maxRequests: 50) { id in
      try await self.getChapterInfo(
        accessToken: accessToken, chapterId: id, includeDimensions: true)
    }
    return detail.toCatalogEntries(series: series, supplementalChapterInfoByChapterId: extra)
  }
  public func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto
  {
    try await transport.json(
      "/api/Reader/get-progress", token: accessToken, query: [("chapterId", chapterId)])
  }
  public func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool)
    async throws -> KavitaChapterInfoDto
  {
    let (data, response) = try await transport.send(
      "/api/Reader/chapter-info", token: accessToken,
      query: [("chapterId", chapterId), ("includeDimensions", String(includeDimensions))],
      timeout: 30)
    return response.statusCode == 204
      ? KavitaChapterInfoDto()
      : try LenientJson.decoder().decode(KavitaChapterInfoDto.self, from: data)
  }
  public func getChapterDetailPlus(accessToken: String, chapterId: Int) async throws
    -> KavitaChapterDetailPlusDto
  {
    let (data, response) = try await transport.send(
      "/api/Chapter/chapter-detail-plus", token: accessToken,
      query: [("chapterId", String(chapterId))])
    return response.statusCode == 204
      ? KavitaChapterDetailPlusDto()
      : try LenientJson.decoder().decode(KavitaChapterDetailPlusDto.self, from: data)
  }
  public func getSeriesMetadata(accessToken: String, seriesId: String) async throws
    -> KavitaSeriesMetadata?
  {
    let (data, response) = try await transport.send(
      "/api/Series/metadata", token: accessToken, query: [("seriesId", seriesId)])
    return response.statusCode == 204
      ? nil
      : try LenientJson.decoder().decode(KavitaSeriesMetadataDto.self, from: data).toMetadata()
  }
  public func getSeriesSummary(accessToken: String, seriesId: String) async throws -> String? {
    try await getSeriesMetadata(accessToken: accessToken, seriesId: seriesId)?.summary
  }
  public func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws {
    try await transport.send(
      "/api/Reader/progress", method: "POST", token: accessToken,
      body: KavitaProgressDto(
        volumeId: progress.volumeId, chapterId: progress.chapterId, pageNum: progress.pageNum,
        seriesId: progress.seriesId, libraryId: progress.libraryId,
        lastModifiedUtc: kavitaInstant(progress.updatedAtEpochMillis)))
  }
  public func updateChapterRating(accessToken: String, seriesId: Int, chapterId: Int, rating: Float)
    async throws
  {
    try await transport.send(
      "/api/Rating/chapter", method: "POST", token: accessToken,
      body: KavitaUpdateRatingDto(
        seriesId: seriesId, chapterId: chapterId, userRating: clamped(rating, 0, 5)))
  }
  public func updateChapterReview(accessToken: String, seriesId: Int, chapterId: Int, body: String?)
    async throws -> KavitaUserReviewDto
  {
    try await transport.json(
      "/api/Review/chapter", method: "POST", token: accessToken,
      body: KavitaUpdateUserReviewDto(seriesId: seriesId, chapterId: chapterId, body: body))
  }
  public func deleteChapterReview(accessToken: String, chapterId: Int) async throws {
    try await transport.send(
      "/api/Review/chapter", method: "DELETE", token: accessToken,
      query: [("chapterId", String(chapterId))])
  }
  public func getAllReviews(accessToken: String, userId: Int?) async throws -> [KavitaUserReviewDto]
  {
    try await transport.json(
      "/api/Review/all", token: accessToken, query: userId.map { [("userId", String($0))] } ?? [])
  }
  public func getReadingHistory(accessToken: String, libraryId: Int) async throws
    -> [KavitaReadingHistoryItemDto]
  {
    try await transport.json(
      "/api/Stats/reading-history", token: accessToken,
      query: [("Libraries", String(libraryId)), ("PageNumber", "0"), ("PageSize", "10000")])
  }
  public func downloadPageImage(
    accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?
  ) async throws -> Data {
    try await transport.send(
      "/api/Reader/image", token: accessToken,
      query: [("chapterId", chapterId), ("page", String(pageIndex))] + keyQuery(apiKey),
      apiKey: apiKey, timeout: 45
    ).0
  }
  public func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data {
    try await transport.send(
      "/api/Reader/thumbnail", token: accessToken,
      query: [("chapterId", chapterId), ("pageNum", String(pageNumber))] + keyQuery(apiKey),
      apiKey: apiKey, timeout: 45
    ).0
  }
  public func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws
    -> Data
  {
    guard let url = resolveSameOriginUrl(coverUrl, baseUrl: transport.baseUrl) else {
      throw KavitaError("Refusing to send Kavita credentials to a different host.")
    }
    return try await transport.send(url, token: accessToken, apiKey: apiKey, absolute: true).0
  }
  public func chapterSize(accessToken: String, chapterId: String, apiKey: String?) async throws -> Int64? {
    try Task.checkCancellation()
    let request = try transport.request(
      "/api/Download/chapter-size", token: accessToken,
      query: [("chapterId", chapterId)] + keyQuery(apiKey), apiKey: apiKey)
    let reply: (Data, URLResponse)
    do {
      reply = try await transport.session.data(for: request)
    } catch {
      // The URL contains the key. Drop URLSession's failing URL, userInfo and underlying errors.
      try Task.checkCancellation()
      if error is CancellationError { throw CancellationError() }
      if let failure = error as? URLError {
        if failure.code == .cancelled { throw CancellationError() }
        throw URLError(failure.code)
      }
      throw KavitaError("Unable to request chapter size.")
    }
    try Task.checkCancellation()
    guard let response = reply.1 as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    // Proxies can echo the entire query in the response, even in JSON problem details.
    try throwIfKavitaError(response, data: Data())
    guard let bytes = Int64(trimmed(String(decoding: reply.0, as: UTF8.self))), bytes > 0 else { return nil }
    return bytes
  }

  public func downloadChapter(
    accessToken: String, chapterId: String, apiKey: String?, destination: URL
  ) async throws {
    let request = try transport.request(
      "/api/Download/chapter", token: accessToken,
      query: [("chapterId", chapterId)] + keyQuery(apiKey), apiKey: apiKey, timeout: 120)
    try await transport.readerDeadline.run(timeout: 120) { [transport] in
      let (bytes, response) = try await transport.session.bytes(for: request)
      // Also release the response when its status lets us reject it without consuming the body.
      defer { bytes.task.cancel() }
      try await withTaskCancellationHandler {
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if response.statusCode == 401 {
          throw KavitaUnauthorizedException(KAVITA_ACCESS_TOKEN_REJECTED_MESSAGE)
        }
        if !(200..<300).contains(response.statusCode) {
          var data = Data()
          for try await byte in bytes { data.append(byte) }
          try throwIfKavitaError(response, data: data)
        }
        try await writeDocumentBody(bytes, response: response, to: destination)
      } onCancel: {
        bytes.task.cancel()
      }
    }
  }
}
private func keyQuery(_ key: String?) -> [(String, String)] {
  nonblank(key).map { [("apiKey", $0)] } ?? []
}
func kavitaInstant(_ millis: Int64) -> String {
  let formatter = ISO8601DateFormatter()
  formatter.timeZone = TimeZone(secondsFromGMT: 0)
  formatter.formatOptions = [.withInternetDateTime]
  let seconds = millis / 1000 - (millis < 0 && millis % 1000 != 0 ? 1 : 0)
  let fraction = (millis % 1000 + 1000) % 1000
  let base = formatter.string(from: Date(timeIntervalSince1970: Double(seconds)))
  return fraction == 0 ? base : String(base.dropLast()) + String(format: ".%03lldZ", fraction)
}

struct KavitaTransport: Sendable {
  let session: URLSession
  let baseUrl: String
  var readerDeadline = KavitaRequestDeadline()
  func request(
    _ path: String, method: String = "GET", token: String? = nil, query: [(String, String)] = [],
    body: (any KavitaWireValue)? = nil, apiKey: String? = nil, timeout: TimeInterval? = nil,
    absolute: Bool = false
  ) throws -> URLRequest {
    let address = absolute ? path : baseUrl + path
    guard var parts = URLComponents(string: address) else { throw URLError(.badURL) }
    if !query.isEmpty {
      let allowed = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
      parts.percentEncodedQuery = query.map { key, value in
        (key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key) + "="
          + (value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value)
      }.joined(separator: "&")
    }
    guard let url = parts.url else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = method
    if let timeout { request.timeoutInterval = timeout }
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    if let key = nonblank(apiKey) { request.setValue(key, forHTTPHeaderField: "x-api-key") }
    if let body {
      request.httpBody = Data(try body.kavitaWireJSON().utf8)
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    return request
  }
  @discardableResult func send(
    _ path: String, method: String = "GET", token: String? = nil, query: [(String, String)] = [],
    body: (any KavitaWireValue)? = nil, apiKey: String? = nil, timeout: TimeInterval? = nil,
    absolute: Bool = false,
    unauthorized: String = KAVITA_ACCESS_TOKEN_REJECTED_MESSAGE
  ) async throws -> (Data, HTTPURLResponse) {
    let request = try request(
      path, method: method, token: token, query: query, body: body, apiKey: apiKey,
      timeout: timeout, absolute: absolute)
    return try await readerDeadline.run(timeout: timeout) {
      let (data, response) = try await session.data(for: request)
      guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
      try throwIfKavitaError(response, data: data, unauthorizedMessage: unauthorized)
      return (data, response)
    }
  }
  func json<T: Decodable>(
    _ path: String, method: String = "GET", token: String? = nil, query: [(String, String)] = [],
    body: (any KavitaWireValue)? = nil, unauthorized: String = KAVITA_ACCESS_TOKEN_REJECTED_MESSAGE
  ) async throws -> T {
    let (data, _) = try await send(
      path, method: method, token: token, query: query, body: body, unauthorized: unauthorized)
    return try LenientJson.decoder().decode(T.self, from: data)
  }
}
func throwIfKavitaError(
  _ response: HTTPURLResponse, data: Data,
  unauthorizedMessage: String = KAVITA_ACCESS_TOKEN_REJECTED_MESSAGE
) throws {
  let status = response.statusCode
  if status == 401 { throw KavitaUnauthorizedException(unauthorizedMessage) }
  guard !(200..<300).contains(status) else { return }
  let description = kavitaStatusDescription(status)
  let body = String(decoding: data, as: UTF8.self)
  let parsed = try? LenientJson.decoder().decode([String: KavitaJSON].self, from: data)
  let summary: String?
  if nonblank(body) == nil {
    summary = nil
  } else if let parsed {
    let title = parsed["title"]?.primitiveContent.flatMap {
      caseInsensitiveCompare($0, description) == 0 ? nil : $0
    }
    summary = nonblank(
      distinctText(
        [title, parsed["detail"]?.primitiveContent, parsed["message"]?.primitiveContent].compactMap
        { $0 }
      ).joined(separator: " - "))
  } else {
    summary = caseInsensitiveCompare(trimmed(body), description) == 0 ? nil : trimmed(body)
  }
  throw KavitaError(
    "Kavita request failed (\(status) \(description))" + (summary.map { ": " + $0 } ?? "."))
}
private func kavitaStatusDescription(_ code: Int) -> String {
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
// LenientJson-backed tree for problem details, JWT claims and legacy journal markers.
indirect enum KavitaJSON: Decodable {
  case primitive(KavitaJsonPrimitive)
  case array([KavitaJSON])
  case object([String: KavitaJSON])
  init(from decoder: any Decoder) throws {
    let c = try decoder.singleValueContainer()
    if let p = try? c.decode(KavitaJsonPrimitive.self) {
      self = .primitive(p)
    } else if let a = try? c.decode([KavitaJSON].self) {
      self = .array(a)
    } else {
      self = .object(try c.decode([String: KavitaJSON].self))
    }
  }
  var primitiveContent: String? { if case .primitive(let p) = self { p.content } else { nil } }
}
