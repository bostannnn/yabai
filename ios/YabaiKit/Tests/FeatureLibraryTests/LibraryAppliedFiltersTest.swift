import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryAppliedFiltersTest {
  @Test("each applied value gets its own chip, in panel order") func test1() throws {
    let state = LibraryFilterState(
      formats: [FormatType.EPUB],
      readingStatuses: [LibraryReadingStatus.FINISHED, LibraryReadingStatus.IN_PROGRESS],
      authors: ["mira Kalden", "Ines Varga"])

    let labels = appliedLibraryFilters(
      state: state,
      panels: [
        LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Format, LibraryFilterPanel.Author,
      ], libraryTitlesById: [:]
    ).map(\.label)

    libraryAssertEqual(["In progress", "Finished", "EPUB", "Ines Varga", "mira Kalden"], labels)
  }

  @Test("removing a chip drops only its value") func test2() throws {
    let state = LibraryFilterState(
      readingStatuses: [LibraryReadingStatus.IN_PROGRESS, LibraryReadingStatus.FINISHED],
      genres: ["Mystery"])

    let inProgress = appliedLibraryFilters(
      state: state, panels: [LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre],
      libraryTitlesById: [:]
    ).first { $0.label == "In progress" }!

    libraryAssertEqual(
      state.copy { $0.readingStatuses = [LibraryReadingStatus.FINISHED] }, inProgress.without)
  }

  @Test("libraries show their titles followed by picks from hidden panels") func test3()
    throws
  {
    let state = LibraryFilterState(libraries: ["2", "1"], tags: ["hidden"])

    let filters = appliedLibraryFilters(
      state: state, panels: [LibraryFilterPanel.Library],
      libraryTitlesById: ["1": "Manga", "2": "Comics"])

    libraryAssertEqual(["Comics", "Manga", "hidden"], filters.map(\.label))
    #expect(filters.last?.without == LibraryFilterState(libraries: ["2", "1"]))
  }
}
