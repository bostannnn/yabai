import CoreModel
import Testing
@testable import AppCore

struct CatalogReuseTests {
  @Test func equalSnapshotSharesItemsButReschedulesAndChangedMetadataReplacesThem() {
    RemoteItemScopeIds.$cache.withValue(.init()) {
      var snapshot = AppCatalogSnapshot(
        libraries: [booksLibrary], catalogItems: [grimmoryBook], items: [grimmoryBook, importedBook],
        downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [],
        includesRemoteItemLocalState: false, remoteItemLocalStateKnownSourceLibraryScopeIds: [],
        progressByItemId: [:], hydratedSources: [.GRIMMORY, .LOCAL], themeMode: .system)
      let first = AppCatalogSnapshotMerge(snapshot)
      #expect(first.activeItemIds == [grimmoryBook.id, importedBook.id])
      let initial = first.apply(AppUiState())
      snapshot.items = snapshot.items.map { $0 }
      let rebuilt = AppCatalogSnapshotMerge(snapshot).apply(initial)
      #expect(sharesCatalogStorage(initial.items, rebuilt.items))
      #expect(initial.itemsIdentity !== rebuilt.itemsIdentity)
      #expect(initial == rebuilt)
      snapshot.items[0].title = "Second edition"
      let changed = AppCatalogSnapshotMerge(snapshot).apply(rebuilt)
      #expect(changed != rebuilt)
      #expect(changed.items.first?.title == "Second edition")
      #expect(rebuilt.items.first?.title == grimmoryBook.title)
    }
  }
}
