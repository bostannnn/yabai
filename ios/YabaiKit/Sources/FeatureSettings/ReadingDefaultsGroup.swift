import CoreModel
import FeatureReaderPreferences

internal struct ReadingDefaultsRow: Hashable, Sendable {
  internal var libraryId: String
  internal var title: String
  internal var direction: ComicReadingDirection?
  internal var mode: ComicReaderMode?
  internal init(
    libraryId: String,
    title: String,
    direction: ComicReadingDirection?,
    mode: ComicReaderMode?
  ) {
    self.libraryId = libraryId
    self.title = title
    self.direction = direction
    self.mode = mode
  }
  internal static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.direction == rhs.direction
      && lhs.mode == rhs.mode
  }
  internal func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.title))
    hasher.combine(self.direction)
    hasher.combine(self.mode)
  }
}

internal func buildReadingDefaultsRows(
  directionLibraries: [ReadingDirectionLibraryUiState], modeLibraries: [ReaderModeLibraryUiState]
) -> [ReadingDefaultsRow] {
  let modesById = ModelStringMap(modeLibraries.map { ($0.libraryId, $0) })
  let rows = directionLibraries.map { library in
    ReadingDefaultsRow(
      libraryId: library.libraryId, title: library.title,
      direction: library.direction, mode: modesById[library.libraryId]?.mode)
  }
  let seen = ModelStringSet(rows.map(\.libraryId))
  return rows
    + modeLibraries.filter { !seen.contains($0.libraryId) }.map { library in
      ReadingDefaultsRow(
        libraryId: library.libraryId, title: library.title, direction: nil, mode: library.mode)
    }
}

internal let ReadingDefaultsNote =
  "Comics in each library open this way, unless you picked something else for a book or a series in the reader."
