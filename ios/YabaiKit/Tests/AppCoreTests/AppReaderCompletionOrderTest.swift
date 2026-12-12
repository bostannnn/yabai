import AppCore
import CoreModel
import Testing

struct AppReaderCompletionOrderTest {
  private func state(_ ids: [String]) -> AppUiState {
    AppUiState(readerListContext: .init(listId: "list:a", title: "The Long Eclipse", itemIds: ids))
  }

  @Test("a book opened from the user's list follows that list")
  func followsList() {
    let ids = ["kavita:item:1", "comic-5"]
    #expect(state(ids).readerCompletionOrder(currentItemId: "kavita:item:1") == ids)
  }

  @Test("a book that isn't in the list follows its series")
  func outsideList() {
    #expect(state(["kavita:item:1"]).readerCompletionOrder(currentItemId: "kavita:item:2").isEmpty)
  }

  @Test("with no list the series decides")
  func noList() {
    #expect(AppUiState().readerCompletionOrder(currentItemId: "kavita:item:2").isEmpty)
  }

  @Test("a list's imported files join what the catalog tables found, once")
  func importedFiles() {
    func item(_ id: String, _ source: SourceType) -> ReadableItem {
      .init(id: id, sourceType: source, libraryId: "lib", title: id, format: .CBZ)
    }
    let remote = item("kavita:item:1", .KAVITA)
    let result = listCompletionCandidates(
      found: [remote], fallbackItems: [remote, item("comic-5", .LOCAL), item("comic-6", .LOCAL)],
      orderedItemIds: ["kavita:item:1", "comic-5"])
    #expect(result.map(\.id) == ["kavita:item:1", "comic-5"])
  }

  @Test func addedListMembershipUsesLiteralIDs() {
    #expect(state(["comic-é"]).readerCompletionOrder(currentItemId: "comic-e\u{301}").isEmpty)
  }
}
