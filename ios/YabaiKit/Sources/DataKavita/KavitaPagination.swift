import CoreNetwork
import Foundation

// Port of KavitaPagination.kt.
private let KAVITA_PAGE_SIZE = 10_000
private let INCOMPLETE_PAGE_MESSAGE = "Kavita returned an incomplete list. Try syncing again."

private struct KavitaPagination: Decodable, Equatable {
  var currentPage: Int
  let totalPages: Int
  let totalItems: Int
}

extension KavitaTransport {
  /// Reads every page the server's `Pagination` header announces. Missing rows can delete books or cached history, so a
  /// list that isn't whole is an error. `id` tells one row from another, so that a repeated page is noticed; rows
  /// without a number of their own are compared whole. `query` puts the page's two parameters among the request's own.
  func pages<Row: Decodable, ID: Hashable>(
    _ path: String, method: String = "GET", token: String,
    body: (any KavitaWireValue)? = nil, id: (Row) -> ID?,
    query: ([(String, String)]) -> [(String, String)] = { $0 }
  ) async throws -> [Row] {
    func page(_ number: Int) async throws -> (rows: [Row], paging: KavitaPagination?) {
      let (data, response) = try await send(
        path, method: method, token: token,
        query: query([("PageNumber", String(number)), ("PageSize", String(KAVITA_PAGE_SIZE))]), body: body)
      let paging = try response.value(forHTTPHeaderField: "Pagination").map {
        try LenientJson.decoder().decode(KavitaPagination.self, from: Data($0.utf8))
      }
      return (try LenientJson.decoder().decode([Row].self, from: data), paging)
    }
    func check(_ whole: Bool) throws {
      if !whole { throw KavitaError(INCOMPLETE_PAGE_MESSAGE) }
    }

    var (rows, first) = try await page(0)
    guard let first else {
      try check(rows.count < KAVITA_PAGE_SIZE)
      return rows
    }
    // Page zero is what was always asked for; after it, follow the server's numbering if that starts at one.
    try check((0...1).contains(first.currentPage) && first.totalPages >= 0)
    try check(first.totalPages > 0 || rows.isEmpty)
    var seen = Set(rows.compactMap(id))
    for offset in stride(from: 1, to: first.totalPages, by: 1) {
      try check(!rows.isEmpty && rows.count < first.totalItems)
      var expected = first
      expected.currentPage += offset
      let next = try await page(expected.currentPage)
      try check(next.paging == expected && !next.rows.isEmpty)
      // A server can move the header on and repeat all or part of an earlier page.
      for row in next.rows {
        if let id = id(row) { try check(seen.insert(id).inserted) }
      }
      rows += next.rows
    }
    try check(rows.count == first.totalItems)
    return rows
  }
}
