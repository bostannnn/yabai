import Testing
@testable import FeatureReaderComics

@MainActor struct ComicPagesStateTest {
  @Test func observed_pages_rebuild_when_item_metadata_changes() async throws {
    let source = try ScreensPageSource(usesItemCount: true)
    let observed = ObservedComicPages(item: screenItem(count: 3), source: source)
    try await observed.observePages()
    #expect(observed.pages.count == 3)
    observed.updateItem(screenItem(count: 5))
    try await observed.observePages()
    #expect(observed.pages.count == 5)
  }
  @Test func observed_pages_rebuild_when_source_pages_change_for_same_item() async throws {
    let source = try ScreensPageSource(count: 5)
    let observed = ObservedComicPages(item: screenItem(count: 5), source: source)
    let task = Task { try await observed.observePages() }; defer { task.cancel() }
    #expect(observed.pages.count == 5)
    source.flow.set(samplePages(count: 2))
    try await comicEventually { observed.pages.count == 2 }
    #expect(source.getCalls == 1)
  }
}
