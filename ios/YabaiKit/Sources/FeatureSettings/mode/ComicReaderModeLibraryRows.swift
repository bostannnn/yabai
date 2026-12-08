import CoreModel
import FeatureReaderPreferences

public func buildComicReaderModeLibraryRows(
  availableLibraries: [Library], preferences: ComicReaderModePreferences, sourceType: SourceType
) -> [ReaderModeLibraryUiState] {
  // Swift's stable sort retains input order for equal root-lowercased UTF-16 titles.
  availableLibraries.filter { $0.sourceType == sourceType }
    .sorted { textLess(rootLower($0.title), rootLower($1.title)) }
    .map { library in
      ReaderModeLibraryUiState(
        libraryId: library.id, title: library.title,
        mode: preferences.libraryModesById[library.id] ?? .paged)
    }
}
