import CoreModel
import GRDB

public func buildFilteredGridRootsQuery(
  sourceType: String, sortMode: LibrarySortMode, filters: LibraryFilterState
) -> DatabaseQuery {
  var args: [String] = []
  var sql = "SELECT r.* FROM library_grid_roots r"
  if sortMode == .LAST_READ {
    sql +=
      " LEFT JOIN (SELECT m.rootId AS rootId, MAX(p.updatedAtEpochMillis) AS lastReadAt "
      + "FROM library_root_members m INNER JOIN reading_progress p ON p.itemId = m.itemId "
      + "WHERE m.sourceType = ? AND p.isExplicitUnreadReset = 0 GROUP BY m.rootId) lr ON lr.rootId = r.id"
    args.append(sourceType)
  }
  sql += " WHERE r.sourceType = ?"
  args.append(sourceType)
  func appendDimension(_ dimension: LibraryFacetDimension, _ values: [String]) {
    guard !values.isEmpty else { return }
    let placeholders = values.map { _ in "?" }.joined(separator: ",")
    sql +=
      " AND EXISTS (SELECT 1 FROM library_root_facets f WHERE f.rootId = r.id "
      + "AND f.dimension = '\(dimension.rawValue)' AND f.value IN (\(placeholders)))"
    args += values
  }
  appendDimension(.FORMAT, filters.formats.map(\.rawValue))
  appendDimension(.LIBRARY, Array(filters.libraries))
  appendDimension(.AUTHOR, Array(filters.authors))
  appendDimension(.SERIES, Array(filters.series))
  appendDimension(.PUBLISHER, Array(filters.publishers))
  appendDimension(.GENRE, Array(filters.genres))
  appendDimension(.TAG, Array(filters.tags))
  appendDimension(.LANGUAGE, Array(filters.languages))
  switch sortMode {
  case .DATE_ADDED: sql += " ORDER BY r.addedAtEpochMillis DESC, r.title COLLATE NOCASE ASC"
  case .LAST_READ:
    sql += " ORDER BY lr.lastReadAt IS NULL, lr.lastReadAt DESC, r.title COLLATE NOCASE ASC"
  default: sql += " ORDER BY r.title COLLATE NOCASE ASC"
  }
  return DatabaseQuery(sql: sql, arguments: StatementArguments(args))
}
