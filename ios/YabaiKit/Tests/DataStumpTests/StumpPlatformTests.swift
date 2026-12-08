import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataStump

struct StumpPlatformTests {
  @Test func nullableJsonElementDistinguishesMissingNullAndExplicitJsonNull() throws {
    let missing = try stumpDecode(StumpMediaMetadataDto.self, from: Data("{}".utf8))
    let null = try stumpDecode(StumpMediaMetadataDto.self, from: Data(#"{"volume":null}"#.utf8))
    #expect(missing.volume == nil)
    #expect(null.volume == nil)
    #expect(try StumpMediaMetadataDto(volume: .null).stumpWireJSON() == #"{"volume":null}"#)
    #expect(try StumpMediaMetadataDto().stumpWireJSON() == "{}")
    let encoder = LenientJson.encoder()
    let encoded = try encoder.encode(StumpMediaMetadataDto(volume: .null))
    #expect(try StumpJSON.parse(encoded) == .object([("volume", .null)]))
  }
  @Test func jsonTreePreservesNumericLexemesAndObjectOrder() throws {
    let dto = try stumpDecode(
      StumpMediaMetadataDto.self,
      from: Data(#"{"volume":1.00,"number":{"b":2,"a":1}}"#.utf8))
    #expect(dto.volume?.displayString == "1.00")
    #expect(dto.number?.displayString == #"{"b":2,"a":1}"#)
    #expect(try dto.stumpWireJSON() == #"{"volume":1.00,"number":{"b":2,"a":1}}"#)
  }
  @Test func kotlinIntPageArithmeticWrapsRatherThanTraps() throws {
    let progress = StumpMediaProgressDto(
      readProgress: StumpActiveReadingSessionDto(page: Int(Int32.min))
    )
    .toReadingProgress(itemId: "i", pageCount: nil)
    #expect(progress?.page == Int(Int32.max))
    #expect(stumpNextPage(Int(Int32.max)) == Int(Int32.min))
  }
  @Test func literalEqualityHashingAndFacetCaseMappingMatchKotlin() throws {
    let a = StumpLibraryNodeDto(id: "é")
    let b = StumpLibraryNodeDto(id: "e\u{301}")
    #expect(a != b)
    #expect(Set([a, b]).count == 2)
    let detail = StumpSeriesDetailDto(media: [
      StumpMediaNodeDto(
        id: "m", extension: "cbz",
        metadata: StumpMediaMetadataDto(genres: [" ΟΣ ", "ος", "é", "e\u{301}", "Sci-Fi", "sci-fi"])
      )
    ])
    let entry = try #require(
      detail.toCatalogEntries(baseUrl: "https://stump.example", series: series).first)
    #expect(
      entry.item.comicMetadata?.genres.map(textKey)
        == ["ΟΣ", "é", "e\u{301}", "Sci-Fi"].map(textKey))
  }
  @Test func dtoDefaultsAndUnknownFieldsUseLenientJson() throws {
    let dto = try stumpDecode(StumpMediaNodeDto.self, from: Data(#"{"unknown":true}"#.utf8))
    #expect(dto == StumpMediaNodeDto())
    #expect(try dto.stumpWireJSON() == "{}")
    #expect(throws: DecodingError.self) {
      try stumpDecode(StumpMediaProgressDto.self, from: Data(#"{"pages":"7"}"#.utf8))
    }
    #expect(
      try stumpDecode(StumpMediaProgressDto.self, from: Data(#"{"pages":7.0}"#.utf8)).pages == 7)
  }
  @Test func blankStatusBodyUsesKtorReasonPhraseAndKeepsNonblankWhitespace() async throws {
    let blank = HTTPFixture { _ in StubReply(" \t\n", status: 404) }
    do {
      _ = try await blank.api.downloadThumbnail(accessToken: "t", mediaId: "m")
      Issue.record("Expected failure")
    } catch let e as StumpError { #expect(e.message == "Not Found") }
    let text = HTTPFixture { _ in StubReply(" busy \n", status: 503) }
    do {
      _ = try await text.api.downloadThumbnail(accessToken: "t", mediaId: "m")
      Issue.record("Expected failure")
    } catch let e as StumpError { #expect(e.message == " busy \n") }
  }
  @Test func preservesInjectedSocketTimeoutAndWrapsOutgoingPage() async throws {
    let http = HTTPFixture { _ in StubReply(#"{"data":{}}"#) }
    try await http.api.updatePagedProgress(
      accessToken: "t", mediaId: "m", pageIndex: Int(Int32.max))
    let request = try #require(http.requests.first)
    #expect(request.timeoutInterval == http.session.configuration.timeoutIntervalForRequest)
    #expect(request.bodyText.contains(#""page":-2147483648"#))
  }
  @Test func graphQlExceptionPreservesEveryDetailAndIncompleteDefault() throws {
    let errors = [
      StumpGraphQlErrorDetail(message: "one", path: ["media", "0"], extensionCode: "INTERNAL"),
      StumpGraphQlErrorDetail(message: "two"),
    ]
    let error = StumpGraphQlException(errors: errors)
    #expect(error.errors == errors)
    #expect(error.message == "media.0: one")
    #expect(StumpSeriesDetailResult(entries: [], errors: errors).isIncomplete)
    #expect(!StumpSeriesDetailResult(entries: [], errors: errors, isIncomplete: false).isIncomplete)
    #expect(!StumpSeriesDetailResult(entries: []).isIncomplete)
  }
  @Test func protocolDefaultDetailResultForwardsToRequirement() async throws {
    let http = HTTPFixture { _ in StubReply() }
    let api: any StumpApi = DefaultDetailApi(base: http.api)
    let result = try await api.getSeriesDetailResult(accessToken: "t", series: series)
    #expect(result.entries.count == 1)
    #expect(result.entries.first?.item.remoteId == "default-detail")
    #expect(result.errors.isEmpty)
    #expect(!result.isIncomplete)
    #expect(http.requests.isEmpty)
  }
  @Test func concreteDetailResultDispatchKeepsPartialErrorsThroughProtocol() async throws {
    let http = HTTPFixture { _ in
      StubReply(#"{"data":{"seriesById":{"media":[]}},"errors":[{"message":"partial"}]}"#)
    }
    let api: any StumpApi = http.api
    let result = try await api.getSeriesDetailResult(accessToken: "t", series: series)
    #expect(result.errors.map(\.message) == ["partial"])
    #expect(result.isIncomplete)
    #expect(http.requests.count == 1)
  }
  @Test func downloadTruncatesOnlyAfterSuccessAndWritesBinaryData() async throws {
    let destination = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data(repeating: 65, count: 100).write(to: destination)
    let http = HTTPFixture { _ in StubReply("a\0é") }
    try await http.api.downloadMediaFile(accessToken: "t", mediaId: "m", destination: destination)
    #expect(try Data(contentsOf: destination) == Data("a\0é".utf8))
  }
  private var series: StumpSeriesEntry {
    StumpSeriesEntry(id: "s", libraryId: "l", title: "Series", coverUrl: nil)
  }
}

private struct DefaultDetailApi: StumpApi {
  let base: KtorStumpApi
  func login(username: String, password: String) async throws -> StumpSession {
    return try await base.login(username: username, password: password)
  }
  func refreshSession(refreshToken: String) async throws -> StumpSession {
    return try await base.refreshSession(refreshToken: refreshToken)
  }
  func getLibraries(accessToken: String) async throws -> [Library] {
    return try await base.getLibraries(accessToken: accessToken)
  }
  func getSeries(accessToken: String, libraryId: String) async throws -> [StumpSeriesEntry] {
    return try await base.getSeries(accessToken: accessToken, libraryId: libraryId)
  }
  func getSeriesDetail(accessToken: String, series: StumpSeriesEntry) async throws
    -> [StumpMediaCatalogEntry]
  {
    let item = ReadableItem(
      id: "i", sourceType: .STUMP, libraryId: "l", remoteId: "default-detail", title: "T",
      format: .CBZ, kind: .COMIC)
    return [StumpMediaCatalogEntry(item: item, progress: nil)]
  }
  func getProgress(accessToken: String, mediaId: String, itemId: String, pageCount: Int?)
    async throws -> ReadingProgress?
  {
    return try await base.getProgress(
      accessToken: accessToken, mediaId: mediaId, itemId: itemId, pageCount: pageCount)
  }
  func updatePagedProgress(accessToken: String, mediaId: String, pageIndex: Int) async throws {
    try await base.updatePagedProgress(
      accessToken: accessToken, mediaId: mediaId, pageIndex: pageIndex)
  }
  func markMediaComplete(accessToken: String, mediaId: String, isComplete: Bool, pageIndex: Int?)
    async throws
  {
    try await base.markMediaComplete(
      accessToken: accessToken, mediaId: mediaId, isComplete: isComplete, pageIndex: pageIndex)
  }
  func downloadPageImage(accessToken: String, mediaId: String, pageIndex: Int) async throws -> Data
  {
    return try await base.downloadPageImage(
      accessToken: accessToken, mediaId: mediaId, pageIndex: pageIndex)
  }
  func downloadThumbnail(accessToken: String, mediaId: String) async throws -> Data {
    return try await base.downloadThumbnail(accessToken: accessToken, mediaId: mediaId)
  }
  func downloadSeriesThumbnail(accessToken: String, seriesId: String) async throws -> Data {
    return try await base.downloadSeriesThumbnail(accessToken: accessToken, seriesId: seriesId)
  }
  func downloadUrl(accessToken: String, url: String) async throws -> Data {
    return try await base.downloadUrl(accessToken: accessToken, url: url)
  }
  func downloadMediaFile(accessToken: String, mediaId: String, destination: URL) async throws {
    try await base.downloadMediaFile(
      accessToken: accessToken, mediaId: mediaId, destination: destination)
  }
}
