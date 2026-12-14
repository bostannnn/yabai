import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataKavita

struct KavitaPlatformTests {
  @Test func catalogRequestsAndActiveKey() async throws {
    let http = HTTPFixture { request in
      switch request.url?.path {
      case "/api/Account/login":
        return StubReply(#"{"token":"access","refreshToken":"refresh","apiKey":"saved"}"#)
      case "/api/Account/refresh-token": return StubReply(#"{"token":"new","refreshToken":"next"}"#)
      case "/api/Library/libraries": return StubReply(#"[{"id":5,"name":"Books","type":0},{}]"#)
      case "/api/Account": return StubReply(#"{"id":7}"#)
      case "/api/Series/all-v2": return StubReply(#"[{"id":12,"libraryId":5,"format":1}]"#)
      case "/api/Series/recently-updated-series":
        return StubReply(#"[{"seriesId":12,"count":1},{}]"#)
      case "/api/Reader/get-progress": return StubReply(#"{"pageNum":9}"#)
      default: throw KavitaError("Unexpected request")
      }
    }
    let api = http.api
    _ = try await api.login(username: "reader", password: "password")
    let renewed = try await api.refreshSession(refreshToken: "refresh")
    #expect(renewed.apiKey == "saved")
    #expect(try await api.getLibraries(accessToken: "token").single().contentType == .BOOKS)
    #expect(try await api.getCurrentUserId(accessToken: "token") == 7)
    let initial = try await api.getSeries(accessToken: "token")
    #expect(
      initial.single().coverUrl
        == "http://kavita.example/api/Image/series-cover?seriesId=12&apiKey=saved")
    _ = try await api.getSeries(accessToken: "token", apiKey: "replacement")
    let remembered = try await api.getSeries(accessToken: "token", apiKey: " ")
    #expect(remembered.single().coverUrl?.hasSuffix("apiKey=replacement") == true)
    #expect(try await api.getRecentlyUpdatedSeries(accessToken: "token").single().seriesId == "12")
    #expect(try await api.getProgress(accessToken: "token", chapterId: "21").pageNum == 9)
    let requests = http.requests
    expectRequest(
      requests[1], "POST", "http://kavita.example/api/Account/refresh-token",
      body: #"{"refreshToken":"refresh"}"#, token: nil)
    expectRequest(requests[2], "GET", "http://kavita.example/api/Library/libraries")
    expectRequest(requests[3], "GET", "http://kavita.example/api/Account")
    for request in requests[4...6] {
      expectRequest(
        request, "POST",
        "http://kavita.example/api/Series/all-v2?PageNumber=0&PageSize=10000&context=1", body: "{}")
    }
    expectRequest(
      requests[7], "POST",
      "http://kavita.example/api/Series/recently-updated-series?PageNumber=0&PageSize=10000")
    expectRequest(requests[8], "GET", "http://kavita.example/api/Reader/get-progress?chapterId=21")
  }
  @Test func journalRequestsAndTimestampPrecision() async throws {
    let http = HTTPFixture { request in
      switch request.url?.path {
      case "/api/Review/all": return StubReply(#"[{"id":9,"body":"Review"}]"#)
      case "/api/Stats/reading-history": return StubReply(#"[{"sessionId":123}]"#)
      case "/api/Review/chapter" where request.httpMethod == "POST":
        return StubReply(#"{"id":9,"body":"Review"}"#)
      case "/api/Chapter/chapter-detail-plus": return StubReply(status: 204)
      case "/api/Series/metadata": return StubReply(status: 204)
      default: return StubReply()
      }
    }
    let api = http.api
    let progress = KavitaProgressUpdate(
      libraryId: 5, seriesId: 12, volumeId: 7, chapterId: 21, pageNum: 28,
      updatedAtEpochMillis: 1_775_729_730_123)
    try await api.updateProgress(accessToken: "token", progress: progress)
    try await api.updateChapterRating(accessToken: "token", seriesId: 12, chapterId: 21, rating: 7)
    #expect(
      try await api.updateChapterReview(
        accessToken: "token", seriesId: 12, chapterId: 21, body: nil
      ).id == 9)
    try await api.deleteChapterReview(accessToken: "token", chapterId: 21)
    #expect(try await api.getAllReviews(accessToken: "token", userId: 7).single().id == 9)
    _ = try await api.getAllReviews(accessToken: "token")
    #expect(
      try await api.getReadingHistory(accessToken: "token", libraryId: 5).single().sessionId == 123)
    #expect(
      try await api.getChapterDetailPlus(accessToken: "token", chapterId: 21)
        == KavitaChapterDetailPlusDto())
    #expect(try await api.getSeriesMetadata(accessToken: "token", seriesId: "12") == nil)
    let r = http.requests
    expectRequest(
      r[0], "POST", "http://kavita.example/api/Reader/progress",
      body:
        #"{"volumeId":7,"chapterId":21,"pageNum":28,"seriesId":12,"libraryId":5,"lastModifiedUtc":"2026-04-09T10:15:30.123Z"}"#
    )
    expectRequest(
      r[1], "POST", "http://kavita.example/api/Rating/chapter",
      body: #"{"seriesId":12,"chapterId":21,"userRating":5.0}"#)
    expectRequest(
      r[2], "POST", "http://kavita.example/api/Review/chapter",
      body: #"{"seriesId":12,"chapterId":21}"#)
    expectRequest(r[3], "DELETE", "http://kavita.example/api/Review/chapter?chapterId=21")
    expectRequest(r[4], "GET", "http://kavita.example/api/Review/all?userId=7")
    expectRequest(r[5], "GET", "http://kavita.example/api/Review/all")
    expectRequest(
      r[6], "GET",
      "http://kavita.example/api/Stats/reading-history?Libraries=5&PageNumber=0&PageSize=10000")
    expectRequest(r[7], "GET", "http://kavita.example/api/Chapter/chapter-detail-plus?chapterId=21")
    #expect(kavitaInstant(0) == "1970-01-01T00:00:00Z")
    #expect(kavitaInstant(-1) == "1969-12-31T23:59:59.999Z")
    #expect(kavitaInstant(1200) == "1970-01-01T00:00:01.200Z")
  }
  @Test func remainingListRequests() async throws {
    let http = HTTPFixture { request in
      request.url?.path == "/api/ReadingList/create"
        ? StubReply(#"{"id":4,"title":"New"}"#) : StubReply()
    }
    #expect(try await http.lists.createReadingList(accessToken: "token", title: "New").id == "4")
    try await http.lists.addChapterToReadingList(
      accessToken: "token", readingListId: "4", chapterId: "21")
    try await http.lists.deleteReadingList(accessToken: "token", readingListId: "4")
    expectRequest(
      http.requests[0], "POST", "http://kavita.example/api/ReadingList/create",
      body: #"{"title":"New"}"#)
    expectRequest(
      http.requests[1], "POST", "http://kavita.example/api/ReadingList/update-by-chapter",
      body: #"{"readingListId":4,"chapterId":21,"seriesId":0}"#)
    expectRequest(
      http.requests[2], "DELETE", "http://kavita.example/api/ReadingList?readingListId=4")
    await #expect(throws: KavitaError.self) {
      try await http.lists.addChapterToReadingList(
        accessToken: "token", readingListId: "bad", chapterId: "21")
    }
    #expect(http.requests.count == 3)
  }
  @Test func readerTimeoutsHeadersAndStreaming() async throws {
    let http = HTTPFixture { request in
      StubReply(request.url?.path == "/api/Reader/chapter-info" ? "{}" : "chapter bytes")
    }
    let api = http.api
    _ = try await api.getChapterInfo(accessToken: "token", chapterId: "21", includeDimensions: true)
    #expect(
      try await api.downloadPageImage(
        accessToken: "token", chapterId: "21", pageIndex: 0, apiKey: "a+b=")
        == Data("chapter bytes".utf8))
    _ = try await api.downloadPageThumbnail(
      accessToken: "token", chapterId: "21", pageNumber: 1, apiKey: " ")
    let destination = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("old, longer contents to be truncated".utf8).write(to: destination)
    try await api.downloadChapter(
      accessToken: "token", chapterId: "21", apiKey: "a+b=", destination: destination)
    #expect(try Data(contentsOf: destination) == Data("chapter bytes".utf8))
    let r = http.requests
    #expect(r.map(\.timeoutInterval) == [30, 45, 45, 120])
    expectRequest(
      r[1], "GET", "http://kavita.example/api/Reader/image?chapterId=21&page=0&apiKey=a%2Bb%3D")
    expectRequest(r[2], "GET", "http://kavita.example/api/Reader/thumbnail?chapterId=21&pageNum=1")
    expectRequest(
      r[3], "GET", "http://kavita.example/api/Download/chapter?chapterId=21&apiKey=a%2Bb%3D")
    #expect(r[1].value(forHTTPHeaderField: "x-api-key") == "a+b=")
    #expect(r[2].value(forHTTPHeaderField: "x-api-key") == nil)
    #expect(r[3].value(forHTTPHeaderField: "x-api-key") == "a+b=")
  }
  @Test func credentialScopeAndRejectedDownloadLeaveFileUntouched() async throws {
    let http = HTTPFixture { _ in StubReply(status: 401) }
    await #expect(throws: KavitaError("Refusing to send Kavita credentials to a different host.")) {
      try await http.api.downloadCover(
        accessToken: "token", coverUrl: "https://elsewhere.example/cover", apiKey: "secret")
    }
    #expect(http.requests.isEmpty)
    let destination = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)
    await #expect(throws: KavitaUnauthorizedException()) {
      try await http.api.downloadChapter(
        accessToken: "token", chapterId: "21", apiKey: nil, destination: destination)
    }
    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
  }
  @Test func supplementalFailureAndBudgetSemantics() async throws {
    let detail = KavitaSeriesDetailDto(chapters: [
      KavitaChapterDto(), KavitaChapterDto(id: 1), KavitaChapterDto(id: 1), KavitaChapterDto(id: 2),
    ])
    var calls: [String] = []
    let result = try await detail.resolveSupplementalChapterInfo(maxRequests: 2) { id in
      calls.append(id)
      throw KavitaError("not available")
    }
    #expect(calls == ["1"])
    #expect(result.isEmpty)  // A missing id still consumes a place in take(maxRequests).
    for error: any Error in [
      CancellationError(), KavitaUnauthorizedException(), URLError(.cancelled),
    ] {
      var attempts = 0
      do {
        _ = try await detail.resolveSupplementalChapterInfo { _ in
          attempts += 1
          throw error
        }
        Issue.record("Expected cancellation/authorization to propagate")
      } catch { #expect(attempts == 1) }
    }
  }
  @Test func renewalDoesNotFallbackOnNetworkFailureOrCancellation() async throws {
    for failure: any Error in [URLError(.cannotConnectToHost), CancellationError()] {
      let api = FailingRenewalApi(failure: failure)
      do {
        _ = try await api.renewSession(
          accessToken: "access", refreshToken: "refresh", apiKey: "key")
        Issue.record("Expected failure")
      } catch { #expect(!api.usedKey) }
    }
  }
  @Test func journalCancellationAndAuthorizationDoNotChangeCacheOrDirtyState() async throws {
    let item = readableItem(sourceType: .KAVITA, remoteId: "42")
    for failure: any Error in [
      CancellationError(), KavitaUnauthorizedException(), URLError(.cancelled),
    ] {
      let repository = RecordingJournalRepository(dirtyEntries: [
        journalEntry(item: item, rating: 5, reviewText: "Review")
      ])
      do {
        try await pullKavitaJournalCache(
          api: FakeKavitaApi(reviewFailure: failure), accessToken: "token", libraries: [],
          entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
          journalRepository: repository)
        Issue.record("Expected pull failure")
      } catch { #expect(repository.replacedSourceType == nil) }
      do {
        try await pushDirtyKavitaJournalEntries(
          api: FakeKavitaApi(chapterInfoFailures: ["42": failure]), accessToken: "token",
          entries: [item], journalRepository: repository, itemsAreWholeCatalog: true)
        Issue.record("Expected push failure")
      } catch { #expect(repository.markedSyncStates.isEmpty) }
    }
  }
  @Test func remotePusherUsesOnlyKavitaAndHonorsGate() async throws {
    let client = RecordingSessionClient()
    let repository = RecordingJournalRepository()
    let pusher = KavitaRemoteJournalPusher(sessionClient: client, journalRepository: repository)
    let kavita = readableItem(sourceType: .KAVITA, remoteId: "42")
    let local = readableItem(sourceType: .LOCAL, remoteId: "43")
    #expect(try await pusher.pushPendingJournalEntries(items: [local]).isEmpty)
    #expect(
      try await pusher.pushPendingJournalEntries(items: [kavita], pushJournalEntries: false).isEmpty
    )
    #expect(client.calls.isEmpty)
    let errors = try await pusher.pushPendingJournalEntries(items: [local, kavita])
    #expect(client.calls == [[kavita]])
    #expect(errors.count == 1)
    #expect(errors.first as? KavitaError == KavitaError("recorded"))
  }
  @Test func literalIdentityAndRootCaseMapping() {
    #expect(plusDistinct(["ΟΣ", "ος", "é", "e\u{301}"], []) == ["ΟΣ", "é", "e\u{301}"])
    #expect(KavitaPersonDto(name: "é") != KavitaPersonDto(name: "e\u{301}"))
    #expect(Set([KavitaPersonDto(name: "é"), KavitaPersonDto(name: "e\u{301}")]).count == 2)
    #expect(languageFacetNames("\u{00A0}en\u{00A0}") == ["en"])
  }
  @Test func fixtureHarnessRejectsUnknownFunctionsAndWrongOutputs() throws {
    #expect(throws: FixtureFailure.self) { try fixtureHandler("unexpected", in: [:]) }
    let a = try FixtureJSON.parse(Data(#"{"x":[1,2],"title":"é"}"#.utf8))
    let b = try FixtureJSON.parse(Data(#"{"x":[2,1],"title":"é"}"#.utf8))
    let c = try FixtureJSON.parse(Data("{\"x\":[1,2],\"title\":\"e\u{301}\"}".utf8))
    #expect(a != b)
    #expect(a != c)
  }
}
private final class FailingRenewalApi: TestKavitaApi, @unchecked Sendable {
  let failure: any Error
  var usedKey = false
  init(failure: any Error) { self.failure = failure }
  override func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?)
    async throws -> KavitaSession
  { throw failure }
  override func loginWithApiKey(apiKey: String) async throws -> KavitaSession {
    usedKey = true
    throw failure
  }
}
private final class RecordingSessionClient: KavitaJournalSessionClient, @unchecked Sendable {
  var calls: [[ReadableItem]] = []
  func pushDirtyJournalEntries(
    items: [ReadableItem], journalRepository: any JournalRepository, pushJournalEntries: Bool
  ) async throws -> [any Error] {
    calls.append(items)
    return [KavitaError("recorded")]
  }
}
