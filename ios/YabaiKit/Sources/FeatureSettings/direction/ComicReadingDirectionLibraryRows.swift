import CoreModel
import FeatureReaderPreferences

public func buildComicReadingDirectionLibraryRows(
  availableLibraries: [Library], preferences: ComicReadingDirectionPreferences,
  sourceType: SourceType
) -> [ReadingDirectionLibraryUiState] {
  // Swift's stable sort retains input order for equal root-lowercased UTF-16 titles.
  availableLibraries.filter { $0.sourceType == sourceType }
    .sorted { textLess(rootLower($0.title), rootLower($1.title)) }
    .map { library in
      ReadingDirectionLibraryUiState(
        libraryId: library.id, title: library.title,
        direction: preferences.libraryDirectionsById[library.id] ?? .ltr)
    }
}
