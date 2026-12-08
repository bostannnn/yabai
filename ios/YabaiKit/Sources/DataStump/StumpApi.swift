import CoreModel
import CoreNetwork
import Foundation

// Port of StumpApi.kt.

public struct StumpSession: Hashable, Sendable {
  public var accessToken: String
  public var refreshToken: String?
  public init(accessToken: String, refreshToken: String?) {
    self.accessToken = accessToken
    self.refreshToken = refreshToken
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.accessToken) == textKey(rhs.accessToken)
      && lhs.refreshToken.map(textKey) == rhs.refreshToken.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.accessToken))
    hasher.combine(self.refreshToken.map(textKey))
  }
}

public struct StumpSeriesEntry: Hashable, Sendable {
  public var id: String
  public var libraryId: String
  public var title: String
  public var coverUrl: String?
  public init(id: String, libraryId: String, title: String, coverUrl: String?) {
    self.id = id
    self.libraryId = libraryId
    self.title = title
    self.coverUrl = coverUrl
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id) && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.title))
    hasher.combine(self.coverUrl.map(textKey))
  }
}

public struct StumpMediaCatalogEntry: Hashable, Sendable {
  public var item: ReadableItem
  public var progress: ReadingProgress?
  public var isExplicitUnreadReset: Bool
  public init(item: ReadableItem, progress: ReadingProgress?, isExplicitUnreadReset: Bool = false) {
    self.item = item
    self.progress = progress
    self.isExplicitUnreadReset = isExplicitUnreadReset
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.item == rhs.item && lhs.progress == rhs.progress
      && lhs.isExplicitUnreadReset == rhs.isExplicitUnreadReset
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.item)
    hasher.combine(self.progress)
    hasher.combine(self.isExplicitUnreadReset)
  }
}

public struct StumpSeriesDetailResult: Hashable, Sendable {
  public var entries: [StumpMediaCatalogEntry]
  public var errors: [StumpGraphQlErrorDetail]
  public var isIncomplete: Bool
  public init(
    entries: [StumpMediaCatalogEntry], errors: [StumpGraphQlErrorDetail] = [],
    isIncomplete: Bool? = nil
  ) {
    self.entries = entries
    self.errors = errors
    self.isIncomplete = isIncomplete ?? !errors.isEmpty
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.entries == rhs.entries && lhs.errors == rhs.errors && lhs.isIncomplete == rhs.isIncomplete
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.entries)
    hasher.combine(self.errors)
    hasher.combine(self.isIncomplete)
  }
}

public protocol StumpApi: Sendable {
  func login(username: String, password: String) async throws -> StumpSession
  func refreshSession(refreshToken: String) async throws -> StumpSession
  func getLibraries(accessToken: String) async throws -> [Library]
  func getSeries(accessToken: String, libraryId: String) async throws -> [StumpSeriesEntry]
  func getSeriesDetail(accessToken: String, series: StumpSeriesEntry) async throws
    -> [StumpMediaCatalogEntry]
  func getSeriesDetailResult(accessToken: String, series: StumpSeriesEntry) async throws
    -> StumpSeriesDetailResult
  func getProgress(accessToken: String, mediaId: String, itemId: String, pageCount: Int?)
    async throws -> ReadingProgress?
  func updatePagedProgress(accessToken: String, mediaId: String, pageIndex: Int) async throws
  func markMediaComplete(accessToken: String, mediaId: String, isComplete: Bool, pageIndex: Int?)
    async throws
  func downloadPageImage(accessToken: String, mediaId: String, pageIndex: Int) async throws -> Data
  func downloadThumbnail(accessToken: String, mediaId: String) async throws -> Data
  func downloadSeriesThumbnail(accessToken: String, seriesId: String) async throws -> Data
  func downloadUrl(accessToken: String, url: String) async throws -> Data
  func downloadMediaFile(accessToken: String, mediaId: String, destination: URL) async throws
}

extension StumpApi {
  public func getSeriesDetailResult(accessToken: String, series: StumpSeriesEntry) async throws
    -> StumpSeriesDetailResult
  {
    StumpSeriesDetailResult(
      entries: try await getSeriesDetail(accessToken: accessToken, series: series))
  }
}

public struct StumpError: Error, LocalizedError {
  public let message: String
  public init(_ message: String) { self.message = message }
  public var errorDescription: String? { message }
}
public struct StumpUnauthorizedException: Error, LocalizedError {
  public init() {}
  public var message: String { "Stump access token expired." }
  public var errorDescription: String? { message }
}

// Immutable client: the injected session owns transport state and its timeout policy.
public struct KtorStumpApi: StumpApi {
  private let httpClient: URLSession
  private let normalizedBaseUrl: String
  private var restBaseUrl: String { normalizedBaseUrl + "/api/v2" }
  private var graphQlUrl: String { normalizedBaseUrl + "/api/graphql" }

  public init(httpClient: URLSession, baseUrl: String) {
    self.httpClient = httpClient
    let trimmed = stumpTrimSlashes(baseUrl)
    if let regex = try? NSRegularExpression(pattern: "/api(?:/v\\d+)?$") {
      normalizedBaseUrl = regex.stringByReplacingMatches(
        in: trimmed,
        range: NSRange(location: 0, length: trimmed.utf16.count), withTemplate: "")
    } else {
      normalizedBaseUrl = trimmed
    }
  }
  public func login(username: String, password: String) async throws -> StumpSession {
    let data = try await send(
      restBaseUrl + "/auth/login?create_session=false&generate_token=true",
      method: "POST", body: StumpLoginRequestDto(username: username, password: password))
    return try stumpDecode(StumpLoginResponseDto.self, from: data).toSession()
  }
  public func refreshSession(refreshToken: String) async throws -> StumpSession {
    let data = try await send(
      restBaseUrl + "/auth/refresh-token", method: "POST", token: refreshToken)
    return try stumpDecode(StumpRefreshTokenResponseDto.self, from: data).toSession()
  }
  public func getLibraries(accessToken: String) async throws -> [Library] {
    let response = try await graphQlRequest(accessToken: accessToken, query: StumpQueries.libraries)
    let dto = try decodeTree(StumpLibrariesQueryData.self, response.data)
    return (dto.libraries?.nodes ?? []).compactMap { $0.toDomain() }
  }
  public func getSeries(accessToken: String, libraryId: String) async throws -> [StumpSeriesEntry] {
    let response = try await graphQlRequest(
      accessToken: accessToken, query: StumpQueries.series,
      variables: .object([("libraryId", .string(libraryId))]))
    let dto = try decodeTree(StumpSeriesQueryData.self, response.data)
    return (dto.series?.nodes ?? []).compactMap {
      $0.toEntry(baseUrl: normalizedBaseUrl, libraryId: libraryId)
    }
  }
  public func getSeriesDetail(accessToken: String, series: StumpSeriesEntry) async throws
    -> [StumpMediaCatalogEntry]
  {
    try await getSeriesDetailResult(accessToken: accessToken, series: series).entries
  }
  public func getSeriesDetailResult(accessToken: String, series: StumpSeriesEntry) async throws
    -> StumpSeriesDetailResult
  {
    let response = try await graphQlRequest(
      accessToken: accessToken, query: StumpQueries.detail,
      variables: .object([("id", .string(series.id))]), allowPartialData: true)
    let dto = try decodeTree(StumpSeriesDetailQueryData.self, response.data)
    return StumpSeriesDetailResult(
      entries: dto.seriesById?.toCatalogEntries(baseUrl: normalizedBaseUrl, series: series) ?? [],
      errors: response.errors)
  }
  public func getProgress(accessToken: String, mediaId: String, itemId: String, pageCount: Int?)
    async throws -> ReadingProgress?
  {
    let response = try await graphQlRequest(
      accessToken: accessToken, query: StumpQueries.progress,
      variables: .object([("id", .string(mediaId))]))
    return try decodeTree(StumpMediaProgressQueryData.self, response.data).mediaById?
      .toReadingProgress(itemId: itemId, pageCount: pageCount)
  }
  public func updatePagedProgress(accessToken: String, mediaId: String, pageIndex: Int) async throws
  {
    _ = try await graphQlRequest(
      accessToken: accessToken, query: StumpQueries.update,
      variables: .object([
        ("id", .string(mediaId)),
        (
          "input",
          .object([("paged", .object([("page", .number(String(stumpNextPage(pageIndex))))]))])
        ),
      ]))
  }
  public func markMediaComplete(
    accessToken: String, mediaId: String, isComplete: Bool, pageIndex: Int?
  ) async throws {
    var variables: [(String, StumpJSON)] = [
      ("id", .string(mediaId)), ("isComplete", .bool(isComplete)),
    ]
    if let pageIndex { variables.append(("page", .number(String(stumpNextPage(pageIndex))))) }
    _ = try await graphQlRequest(
      accessToken: accessToken, query: StumpQueries.complete, variables: .object(variables))
  }
  public func downloadPageImage(accessToken: String, mediaId: String, pageIndex: Int) async throws
    -> Data
  {
    try await send(
      restBaseUrl + "/media/\(mediaId)/page/\(stumpNextPage(pageIndex))", token: accessToken)
  }
  public func downloadThumbnail(accessToken: String, mediaId: String) async throws -> Data {
    try await send(restBaseUrl + "/media/\(mediaId)/thumbnail", token: accessToken)
  }
  public func downloadSeriesThumbnail(accessToken: String, seriesId: String) async throws -> Data {
    try await send(restBaseUrl + "/series/\(seriesId)/thumbnail", token: accessToken)
  }
  public func downloadUrl(accessToken: String, url: String) async throws -> Data {
    guard let sameOrigin = resolveSameOriginUrl(url, baseUrl: normalizedBaseUrl) else {
      throw StumpError("Refusing to send Stump credentials to a different host.")
    }
    return try await send(sameOrigin, token: accessToken)
  }
  public func downloadMediaFile(accessToken: String, mediaId: String, destination: URL) async throws
  {
    let request = try request(restBaseUrl + "/media/\(mediaId)/file", token: accessToken)
    let (bytes, response) = try await httpClient.bytes(for: request)
    defer { bytes.task.cancel() }
    try await withTaskCancellationHandler {
      try Task.checkCancellation()
      guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
      // Headers must win over a failing body and must not truncate an existing destination.
      if response.statusCode == 401 { throw StumpUnauthorizedException() }
      if !(200..<300).contains(response.statusCode) {
        var body = Data()
        for try await byte in bytes { body.append(byte) }
        try throwIfStumpError(response.statusCode, body: body)
      }
      try await writeBody(bytes, to: destination)
    } onCancel: {
      bytes.task.cancel()
    }
  }
  private func graphQlRequest(
    accessToken: String, query: String, variables: StumpJSON = .object([]),
    allowPartialData: Bool = false
  ) async throws -> StumpGraphQlDecodedResponse {
    let data = try await send(
      graphQlUrl, method: "POST", token: accessToken,
      body: StumpGraphQlRequestDto(query: query, variables: variables))
    return try stumpDecode(StumpGraphQlResponseDto.self, from: data).requireGraphQlData(
      allowPartialData: allowPartialData)
  }
  private func decodeTree<T: Decodable>(_ type: T.Type, _ tree: StumpJSON) throws -> T {
    try stumpDecode(type, from: Data(try tree.stumpWireJSON().utf8))
  }
  private func request(
    _ url: String, method: String = "GET", token: String? = nil,
    body: (any StumpWireValue)? = nil
  ) throws -> URLRequest {
    guard let url = URL(string: url) else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.timeoutInterval = httpClient.configuration.timeoutIntervalForRequest
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    if let body {
      request.httpBody = Data(try body.stumpWireJSON().utf8)
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    return request
  }
  private func send(
    _ url: String, method: String = "GET", token: String? = nil,
    body: (any StumpWireValue)? = nil
  ) async throws -> Data {
    let request = try request(url, method: method, token: token, body: body)
    let (data, response) = try await httpClient.data(for: request)
    try Task.checkCancellation()
    guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    try throwIfStumpError(response.statusCode, body: data)
    return data
  }
}
private func throwIfStumpError(_ status: Int, body: Data) throws {
  if status == 401 { throw StumpUnauthorizedException() }
  if (200..<300).contains(status) { return }
  let text = String(decoding: body, as: UTF8.self)
  if stumpContainsIgnoringCase(text, "unauthorized") { throw StumpUnauthorizedException() }
  throw StumpError(nonblank(text) ?? stumpStatusDescription(status))
}
private func stumpStatusDescription(_ code: Int) -> String {
  // Ktor's `HttpStatusCode` descriptions (3.0.3), unlike Foundation's localized lowercase text.
  // 1xx and 2xx never reach this: URLSession handles 1xx and 2xx is success.
  [
    300: "Multiple Choices", 301: "Moved Permanently", 302: "Found", 303: "See Other",
    304: "Not Modified", 305: "Use Proxy", 306: "Switch Proxy", 307: "Temporary Redirect",
    308: "Permanent Redirect",
    400: "Bad Request", 401: "Unauthorized", 402: "Payment Required", 403: "Forbidden",
    404: "Not Found", 405: "Method Not Allowed",
    406: "Not Acceptable", 407: "Proxy Authentication Required", 408: "Request Timeout",
    409: "Conflict", 410: "Gone", 411: "Length Required",
    412: "Precondition Failed", 413: "Payload Too Large", 414: "Request-URI Too Long",
    415: "Unsupported Media Type", 416: "Requested Range Not Satisfiable",
    417: "Expectation Failed", 422: "Unprocessable Entity", 423: "Locked", 424: "Failed Dependency",
    425: "Too Early",
    426: "Upgrade Required", 429: "Too Many Requests",
    431: "Request Header Fields Too Large", 500: "Internal Server Error", 501: "Not Implemented",
    502: "Bad Gateway", 503: "Service Unavailable",
    504: "Gateway Timeout", 505: "HTTP Version Not Supported", 506: "Variant Also Negotiates",
    507: "Insufficient Storage",
  ][code] ?? "Unknown Status Code"
}

private enum StumpQueries {
  static let libraries = """
    query StumpLibraries {
      libraries(pagination: {none: {unpaginated: true}}) {
        nodes {
          id
          name
        }
      }
    }
    """
  static let series = """
    query StumpSeries($libraryId: String!) {
      series(
        filter: {libraryId: {eq: $libraryId}}
        pagination: {none: {unpaginated: true}}
      ) {
        nodes {
          id
          resolvedName
          thumbnail {
            url
          }
        }
      }
    }
    """
  static let detail = """
    query StumpSeriesDetail($id: ID!) {
      seriesById(id: $id) {
        id
        resolvedName
        metadata {
          publisher
          genres
        }
        tags {
          name
        }
        media {
          id
          resolvedName
          extension
          pages
          thumbnail {
            url
          }
          metadata {
            summary
            title
            volume
            number
            pageCount
            publisher
            genres
            language
            year
          }
          tags {
            name
          }
          readProgress {
            page
            percentageCompleted
            updatedAt
          }
          readHistory {
            completedAt
          }
        }
      }
    }
    """
  static let progress = """
    query StumpMediaProgress($id: ID!) {
      mediaById(id: $id) {
        id
        pages
        readProgress {
          page
          percentageCompleted
          updatedAt
        }
        readHistory {
          completedAt
        }
      }
    }
    """
  static let update = """
    mutation StumpUpdatePagedProgress($id: ID!, $input: MediaProgressInput!) {
      updateMediaProgress(id: $id, input: $input) {
        __typename
      }
    }
    """
  static let complete = """
    mutation StumpMarkMediaComplete($id: ID!, $isComplete: Boolean!, $page: Int) {
      markMediaAsComplete(id: $id, isComplete: $isComplete, page: $page) {
        completedAt
      }
    }
    """
}
