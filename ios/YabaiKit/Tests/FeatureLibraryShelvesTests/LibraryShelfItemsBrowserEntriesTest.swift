import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelfItemsBrowserEntriesTest {
  private func state() -> LibraryShelfBrowserState {
    .ContinueReading(items: [
      ContinueReadingShelfItem(
        item: shelfBook(
          id: "zulu", title: "Zulu Sky", author: "Carol", series: "Beta Cycle",
          addedAtEpochMillis: 10), progress: shelfProgress(fraction: 0.9, lastReadAt: 100)),
      ContinueReadingShelfItem(
        item: shelfBook(
          id: "alpha", title: "Alpha Road", author: "Alice", series: "Alpha Cycle",
          addedAtEpochMillis: 30), progress: shelfProgress(fraction: 0.3, lastReadAt: 300)),
      ContinueReadingShelfItem(
        item: shelfBook(
          id: "metro", title: "Metro Gardens", author: "Bob", series: "Gamma Cycle",
          addedAtEpochMillis: 20), progress: shelfProgress(fraction: 0.6, lastReadAt: 200)),
    ])
  }
  private func ids(_ mode: ShelfBrowserSortMode, query: String = "") throws -> [String?] {
    try state().browserEntries(nowEpochMillis: 1000).searchedBy(query).sortedFor(mode).map(
      \.item.remoteId)
  }
  @Test("search filters shelf entries") func search() throws {
    #expect(try ids(.ShelfOrder, query: "metro") == ["metro"])
  }
  @Test("shelf order sort preserves incoming shelf order") func shelfOrder() throws {
    #expect(try ids(.ShelfOrder) == ["zulu", "alpha", "metro"])
  }
  @Test("recent activity sort uses latest shelf activity first") func recentActivity() throws {
    #expect(try ids(.RecentActivity) == ["alpha", "metro", "zulu"])
  }
  @Test("progress sort uses highest progress first") func progress() throws {
    #expect(try ids(.Progress) == ["zulu", "metro", "alpha"])
  }
  @Test("title sort uses shelf entry title") func title() throws {
    #expect(try ids(.Title) == ["alpha", "metro", "zulu"])
  }
  @Test("series sort uses item series metadata") func series() throws {
    #expect(try ids(.Series) == ["alpha", "zulu", "metro"])
  }
  @Test("author sort uses item author metadata") func author() throws {
    #expect(try ids(.Author) == ["alpha", "metro", "zulu"])
  }
  @Test("date added sort uses newest item first") func added() throws {
    #expect(try ids(.DateAdded) == ["alpha", "metro", "zulu"])
  }
}
