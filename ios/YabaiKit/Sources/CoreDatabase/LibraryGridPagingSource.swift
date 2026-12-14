import GRDB

public struct LibraryGridPage: Sendable {
  public let data: [LibraryGridRootEntity]
  public let prevKey: Int?
  public let nextKey: Int?
  public let itemsBefore: Int
  public let itemsAfter: Int
}

/// The limit/offset portion of Room paging used by this module. Count and window share a snapshot.
public struct LibraryGridPagingSource: Sendable {
  public let database: any DatabaseWriter
  public let query: DatabaseQuery
  public let observedTables: [String]

  public func load(key: Int? = nil, loadSize: Int) async throws -> LibraryGridPage {
    guard loadSize > 0, (key ?? 0) >= 0 else { throw PagingError.invalidWindow }
    return try await database.read { db in
      let count =
        try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM (\(query.sql))", arguments: query.arguments)
        ?? 0
      let offset = key ?? 0
      var arguments = query.arguments
      arguments += StatementArguments([loadSize, offset])
      let data = try LibraryGridRootEntity.fetchAll(
        db,
        sql: "SELECT * FROM (\(query.sql)) LIMIT ? OFFSET ?", arguments: arguments)
      let end = offset.addingReportingOverflow(data.count)
      guard !end.overflow else { throw PagingError.invalidWindow }
      return LibraryGridPage(
        data: data,
        prevKey: offset <= 0 || data.isEmpty ? nil : offset,
        nextKey: data.isEmpty || end.partialValue >= count ? nil : end.partialValue,
        itemsBefore: offset, itemsAfter: max(0, count - end.partialValue))
    }
  }

  /// First emits the current window generation, then emits after each relevant committed write.
  /// A caller consumes the first element to register, and treats subsequent elements as stale.
  public func invalidations() -> AsyncValueObservation<Void> {
    observeQuery(database: database, tables: observedTables) { _ in () }
  }
}

public enum PagingError: Error { case invalidWindow }
