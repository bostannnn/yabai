import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelfTabCountsTest {
  private func reading(_ id: String) -> ContinueReadingShelfItem {
    ContinueReadingShelfItem(
      item: ReadableItem(id: id, sourceType: .LOCAL, libraryId: "local", title: id, format: .EPUB),
      progress: ItemProgressSummary(label: "", fraction: 0.4))
  }
  @Test("In progress counts the whole shelf, as the header and See all do") func wholeShelf() {
    let result = libraryShelfTabCounts(
      LibraryShelvesState(continueReading: [reading("a"), reading("b"), reading("c")]),
      readingCardItemId: "a")
    #expect(result.map(\.0) == [.InProgress])
    #expect(result.map(\.1) == [3])
  }
  @Test("In progress hides when the reading card holds its only book") func onlyBook() {
    #expect(
      libraryShelfTabCounts(
        LibraryShelvesState(continueReading: [reading("a")]), readingCardItemId: "a"
      ).isEmpty)
  }
}
