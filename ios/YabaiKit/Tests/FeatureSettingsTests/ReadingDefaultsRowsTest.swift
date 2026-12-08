import CoreModel
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureSettings

struct ReadingDefaultsRowsTest {
  @Test("direction and mode lists join on the library id")
  func test1() {
    let rows = buildReadingDefaultsRows(
      directionLibraries: [
        ReadingDirectionLibraryUiState(libraryId: "a", title: "Comics", direction: .ltr),
        ReadingDirectionLibraryUiState(libraryId: "b", title: "Manga", direction: .rtl),
      ],
      modeLibraries: [
        ReaderModeLibraryUiState(
          libraryId: "b", title: "Manga", mode: ComicReaderMode.allCases.first!),
        ReaderModeLibraryUiState(
          libraryId: "c", title: "Webtoons", mode: ComicReaderMode.allCases.last!),
      ])
    #expect(rows.map(\.libraryId) == ["a", "b", "c"])
    #expect(rows[0].direction == .ltr)
    #expect(rows[0].mode == nil)
    #expect(rows[1].direction == .rtl)
    #expect(rows[1].mode == ComicReaderMode.allCases.first)
    #expect(rows[2].direction == nil)
    #expect(rows[2].mode == ComicReaderMode.allCases.last)
  }
}
