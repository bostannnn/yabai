import CoreModel
import FeatureLibrary
import FeatureSettings

public struct AppCatalogSnapshot: Hashable, Sendable {
  public var libraries: [Library]
  public var catalogItems: [ReadableItem]
  public var items: [ReadableItem]
  public var downloadedRemoteItemIds: ModelStringSet
  public var locallyAvailableRemoteItemIds: ModelStringSet
  public var includesRemoteItemLocalState: Bool
  public var remoteItemLocalStateKnownSourceLibraryScopeIds: ModelStringSet
  public var progressByItemId: ModelStringMap<ItemProgressSummary>
  public var hydratedSources: ModelOrderedSet<SourceType>
  public var themeMode: ThemeMode

  /// The books on the device: `items` is the catalog followed by the imports.
  var importedItems: ArraySlice<ReadableItem> { items.dropFirst(catalogItems.count) }

  public init(
    libraries: [Library], catalogItems: [ReadableItem], items: [ReadableItem],
    downloadedRemoteItemIds: ModelStringSet, locallyAvailableRemoteItemIds: ModelStringSet,
    includesRemoteItemLocalState: Bool, remoteItemLocalStateKnownSourceLibraryScopeIds: ModelStringSet,
    progressByItemId: ModelStringMap<ItemProgressSummary>, hydratedSources: ModelOrderedSet<SourceType>,
    themeMode: ThemeMode
  ) {
    self.libraries = libraries
    self.catalogItems = catalogItems
    self.items = items
    self.downloadedRemoteItemIds = downloadedRemoteItemIds
    self.locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds
    self.includesRemoteItemLocalState = includesRemoteItemLocalState
    self.remoteItemLocalStateKnownSourceLibraryScopeIds = remoteItemLocalStateKnownSourceLibraryScopeIds
    self.progressByItemId = progressByItemId
    self.hydratedSources = hydratedSources
    self.themeMode = themeMode
  }
}
