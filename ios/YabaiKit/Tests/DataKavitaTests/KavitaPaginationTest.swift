import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import DataKavita

/// The requests of KavitaCatalogPagingTest.kt; what a failed sync leaves alone is in AppKavitaTests.
struct KavitaPaginationTest {
  private static let series = "/api/Series/all-v2"
  private static let incomplete = KavitaError("Kavita returned an incomplete list. Try syncing again.")

  private static func reply(_ text: String, page: Int? = nil, total: Int = 2, pages: Int = 2) -> StubReply {
    StubReply(
      text,
      headers: page.map {
        ["Pagination": #"{"currentPage":\#($0),"itemsPerPage":1,"totalItems":\#(total),"totalPages":\#(pages)}"#]
      } ?? [:])
  }
  private static func book(_ id: Int, format: Int = 1) -> String {
    #"{"id":\#(id),"libraryId":5,"format":\#(format)}"#
  }
  /// The replies in order; a request too many is a failure.
  private func server(_ replies: StubReply...) -> HTTPFixture {
    let left = Mutex(replies)
    return HTTPFixture { _ in
      try left.withLock {
        guard !$0.isEmpty else { throw KavitaError("One request too many") }
        return $0.removeFirst()
      }
    }
  }
  private func pages(_ http: HTTPFixture) -> [String?] { http.requests.map { $0.query("PageNumber") } }

  @Test func seriesJoinsCappedPagesBeforeDroppingUnknownFormats() async throws {
    let http = server(
      Self.reply("[\(Self.book(11)),\(Self.book(13, format: 99))]", page: 0, total: 3),
      Self.reply("[\(Self.book(12))]", page: 1, total: 3))
    #expect(try await http.api.getSeries(accessToken: "token").map(\.id) == ["11", "12"])
    #expect(pages(http) == ["0", "1"])
    for request in http.requests {
      #expect(request.url?.path == Self.series && request.query("context") == "1")
      #expect(request.query("PageSize") == "10000" && request.bodyText == "{}")
    }
  }

  @Test func followsAServerThatCountsFromOne() async throws {
    let http = server(
      Self.reply("[\(Self.book(11))]", page: 1), Self.reply("[\(Self.book(12))]", page: 2))
    #expect(try await http.api.getSeries(accessToken: "token").map(\.id) == ["11", "12"])
    #expect(pages(http) == ["0", "2"])
  }

  @Test func aFailedSecondPageFailsTheWholeList() async throws {
    let http = server(Self.reply("[\(Self.book(11))]", page: 1), StubReply(status: 503))
    let error = await #expect(throws: KavitaError.self) { try await http.api.getSeries(accessToken: "token") }
    #expect(error?.message.contains("503") == true)
    #expect(pages(http) == ["0", "2"])
  }

  static let shortAnswers: [[StubReply]] = [
    // The header moves on, the books do not.
    [reply("[\(book(11))]", page: 0), reply("[\(book(11))]", page: 1)],
    // Fewer rows than announced: on the only page, on the last one, and none at all on a later one.
    [reply("[\(book(11))]", page: 0, total: 2, pages: 1)],
    [reply("[\(book(11))]", page: 0, total: 3), reply("[\(book(12))]", page: 1, total: 3)],
    [reply("[\(book(11))]", page: 0), reply("[]", page: 1)],
    // The second page has no header, another number, or another total.
    [reply("[\(book(11))]", page: 0), reply("[\(book(12))]")],
    [reply("[\(book(11))]", page: 0), reply("[\(book(12))]", page: 2)],
    [reply("[\(book(11))]", page: 0), reply("[\(book(12))]", page: 1, total: 4)],
    // Books on no page at all, and a first page that is neither 0 nor 1.
    [reply("[\(book(11))]", page: 0, total: 1, pages: 0)],
    [reply("[\(book(11))]", page: 3)],
  ]
  @Test(arguments: shortAnswers.indices)
  func anIncompleteAnswerIsAFailure(_ index: Int) async throws {
    let left = Mutex(Self.shortAnswers[index])
    let http = HTTPFixture { _ in
      try left.withLock {
        guard !$0.isEmpty else { throw KavitaError("One request too many") }
        return $0.removeFirst()
      }
    }
    await #expect(throws: Self.incomplete) { try await http.api.getSeries(accessToken: "token") }
    #expect(left.withLock { $0.isEmpty })
  }

  /// These rows have no number of their own, or share it: one session can hold two series.
  @Test func repeatedHistoryOrUpdatesAreAFailureAndASharedSessionIsNot() async throws {
    let row = #"[{"sessionId":1,"seriesId":12,"startTimeUtc":"2026-04-21T10:00:00"}]"#
    let history = server(Self.reply(row, page: 0), Self.reply(row, page: 1))
    await #expect(throws: Self.incomplete) {
      try await history.api.getReadingHistory(accessToken: "token", libraryId: 5)
    }
    let update = #"[{"seriesId":12,"chapterId":3,"count":1}]"#
    let updates = server(Self.reply(update, page: 0), Self.reply(update, page: 1))
    await #expect(throws: Self.incomplete) { try await updates.api.getRecentlyUpdatedSeries(accessToken: "token") }
    let shared = server(
      Self.reply(row, page: 0),
      Self.reply(#"[{"sessionId":1,"seriesId":13,"startTimeUtc":"2026-04-21T10:00:00"}]"#, page: 1))
    #expect(try await shared.api.getReadingHistory(accessToken: "token", libraryId: 5).map(\.seriesId) == [12, 13])
  }

  @Test func aFullPageWithoutAHeaderIsAFailureAndASmallOneIsNot() async throws {
    let full = "[" + (1...10_000).map { Self.book($0, format: 99) }.joined(separator: ",") + "]"
    let unannounced = server(Self.reply(full))
    await #expect(throws: Self.incomplete) { try await unannounced.api.getSeries(accessToken: "token") }
    #expect(pages(unannounced) == ["0"])
    let small = server(Self.reply("[\(Self.book(11))]"))
    #expect(try await small.api.getSeries(accessToken: "token").map(\.id) == ["11"])
    #expect(pages(small) == ["0"])
    let empty = server(Self.reply("[]", page: 0, total: 0, pages: 0))
    #expect(try await empty.api.getSeries(accessToken: "token").isEmpty)
  }

  @Test func recentUpdatesHistoryAndReadingListsReadEveryPage() async throws {
    let updates = server(
      Self.reply(#"[{"seriesId":12}]"#, page: 0), Self.reply(#"[{"seriesId":13}]"#, page: 1))
    #expect(try await updates.api.getRecentlyUpdatedSeries(accessToken: "token").map(\.seriesId) == ["12", "13"])

    let history = server(
      Self.reply(#"[{"sessionId":1}]"#, page: 0), Self.reply(#"[{"sessionId":2}]"#, page: 1))
    #expect(try await history.api.getReadingHistory(accessToken: "token", libraryId: 5).map(\.sessionId) == [1, 2])
    #expect(history.requests.map { $0.query("Libraries") } == ["5", "5"])

    let lists = server(
      Self.reply(#"[{"id":1,"title":"One"}]"#, page: 0), Self.reply(#"[{"id":2,"title":"Two"}]"#, page: 1))
    #expect(try await lists.lists.getReadingLists(accessToken: "token").map(\.id) == ["1", "2"])
    #expect(lists.requests.map { $0.query("includePromoted") } == ["true", "true"])
    for http in [updates, history, lists] { #expect(pages(http) == ["0", "1"]) }
  }
}
