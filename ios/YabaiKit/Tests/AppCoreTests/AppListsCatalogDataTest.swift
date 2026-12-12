import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureSettings
import Testing

struct AppListsCatalogDataTest {
  private let book = ReadableItem(
    id: "book-1", sourceType: .KAVITA, libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"),
    remoteId: "book-1", title: "Left Behind", format: .EPUB)
  private let ownList = UserList(
    id: "list-1", name: "Mine", description: nil, kind: .User, order: .Custom, hideFinished: false,
    createdAtEpochMillis: 1, updatedAtEpochMillis: 1, lastOpenedAtEpochMillis: 0, entries: [])
  private var ui: AppUiState {
    AppUiState(items: [book], progressByItemId: [
      book.id: ItemProgressSummary(label: "Continue", fraction: 0.4,
                                   lastReadAtEpochMillis: currentEpochMillis() - 365 * 86_400_000)
    ], connections: [.KAVITA: RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)])
  }

  @Test("catalog data holds what the Lists screen used to work out as it opened")
  func catalogDataHoldsWhatTheListsScreenUsedToWorkOutAsItOpened() throws {
    let data = try ListsCatalogInputs(stored: [ownList], storedShelves: [], uiState: ui).catalogData()
    #expect(data.itemsById[book.id] == book)
    #expect(data.stored.map(\.id) == [ownList.id])
    #expect(data.stalled.kind == .Stalled)
    #expect(data.stalled.entries.map(\.itemId) == [book.id])
    #expect(data.shelves.isEmpty)
  }

  @Test("kept catalog data is reused for the same lists and catalog, and worked out again for a new catalog")
  func keptCatalogDataIsReusedForTheSameListsAndCatalogAndWorkedOutAgainForANewCatalog() throws {
    var state = ui
    let lists = [ownList], shelves: [ServerShelf] = []
    func inputs() -> ListsCatalogInputs {
      ListsCatalogInputs(stored: lists, storedShelves: shelves, uiState: state)
    }
    let data = try inputs().catalogData()
    #expect(data.isFor(inputs()))
    state.items = [book]
    #expect(!data.isFor(inputs()))
  }
}
