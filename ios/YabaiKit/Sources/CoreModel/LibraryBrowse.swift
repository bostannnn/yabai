// Port of LibraryBrowse.kt. Keep behavior aligned with Android.
import Foundation

public enum LibraryBrowseRow: String, CaseIterable, Sendable, Hashable {
  case SET_IN, WHEN, ABOUT, GENRE, MOOD, SHELF, READING, AUTHOR, SERIES, PUBLISHER, LANGUAGE
  public var label: String {
    switch self {
    case .SET_IN: "Set in"
    case .WHEN: "When"
    case .ABOUT: "About"
    case .GENRE: "Genre"
    case .MOOD: "Mood"
    case .SHELF: "Your shelves"
    case .READING: "Your reading"
    case .AUTHOR: "Author"
    case .SERIES: "Series"
    case .PUBLISHER: "Publisher"
    case .LANGUAGE: "Language"
    }
  }
}

public struct LibraryBrowseChip: Hashable, Sendable, ModelCopying {
  public var row: LibraryBrowseRow
  public var value: String

  public init(
    row: LibraryBrowseRow,
    value: String
  ) {
    self.row = row
    self.value = value
  }
}
extension ReadableItem {
  public func libraryBrowseValues(
    _ row: LibraryBrowseRow, _ sorting: LibraryTagSorting,
    readingStatus: LibraryReadingStatus? = nil
  ) -> [String] {
    let f = facetMetadata()
    switch row {
    case .SET_IN:
      return distinctBy(f.tags.filter { sorting.kindOf($0) == .PLACE } + f.locations) {
        textKey(libraryTagKey($0))
      }
    case .WHEN: return f.tags.filter { sorting.kindOf($0) == .ERA }
    case .ABOUT: return f.tags.filter { sorting.kindOf($0) == .THEME }
    case .GENRE: return f.genres
    case .MOOD: return f.moods
    case .SHELF: return f.shelves
    case .READING: return readingStatus.map { [$0.libraryBrowseLabel] } ?? []
    case .AUTHOR: return distinctBy(f.authors + f.writers) { textKey(rootLower($0)) }
    case .SERIES: return f.series
    case .PUBLISHER: return f.publishers
    case .LANGUAGE: return f.languages
    }
  }
}
extension LibraryReadingStatus {
  public var libraryBrowseLabel: String {
    switch self {
    case .NOT_STARTED: "Not started"
    case .IN_PROGRESS: "In progress"
    case .FINISHED: "Finished"
    }
  }
}

extension LibraryBrowseChip {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.row == rhs.row
      && textKey(lhs.value) == textKey(rhs.value)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.row)
    hasher.combine(textKey(self.value))
  }
}
