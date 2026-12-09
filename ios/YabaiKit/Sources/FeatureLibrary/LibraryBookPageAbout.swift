import CoreModel

internal struct LibraryBookPageTagRow: Hashable, Sendable {
  let row: LibraryBrowseRow
  let values: [String]
}
internal func libraryBookPageTagRows(
  genres: [String], tags: [String], locations: [String], sorting: LibraryTagSorting
) -> [LibraryBookPageTagRow] {
  let distinctTags = distinctBy(tags) { textKey(libraryTagKey($0)) }
  let places = distinctBy(distinctTags.filter { sorting.kindOf($0) == .PLACE } + locations) {
    textKey(libraryTagKey($0))
  }
  return [
    LibraryBookPageTagRow(row: .SET_IN, values: places),
    LibraryBookPageTagRow(row: .WHEN, values: distinctTags.filter { sorting.kindOf($0) == .ERA }),
    LibraryBookPageTagRow(
      row: .ABOUT, values: distinctTags.filter { sorting.kindOf($0) == .THEME }),
    LibraryBookPageTagRow(row: .GENRE, values: distinctBy(genres) { textKey(rootLower($0)) }),
  ].filter { !$0.values.isEmpty }
}

extension LibraryBookPageTagRow {
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.row == rhs.row
      && lhs.values.map(textKey) == rhs.values.map(textKey)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(self.row)
    hasher.combine(self.values.map(textKey))
  }
}
