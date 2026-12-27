import AppCore
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLists
import Foundation
import Observation
import YabaiUI
#if os(iOS)
import UIKit
#endif

/// Prepare only the initial viewport, never the entire catalog. This path does
/// not call getCoverUri or depend on a server session becoming reachable.
struct AppCoverWarmup: Sendable {
  let sources: [SourceType: any RemoteCoverDataSource]
  let loader: any LibraryCoverImageLoader
  let palettes: LibraryCoverPalettes?
  /// Pixels in a point. A cover prepared for another screen would be decoded again.
  let scale: CGFloat

  init(sources: [SourceType: any RemoteCoverDataSource], loader: any LibraryCoverImageLoader,
       palettes: LibraryCoverPalettes? = nil, scale: CGFloat = 1) {
    self.sources = sources
    self.loader = loader
    self.palettes = palettes
    self.scale = scale
  }

  /// Folders of Lists whose covers are ready before Lists is opened: about three screens of the drawer.
  static let folders = 24

  @concurrent func prepare(
    _ items: [ReadableItem], variant: LibraryCoverImageVariant, limit: Int? = nil
  ) async throws {
    // Leave enough of the shared budget for list previews and on-screen requests.
    let limit = limit ?? (variant == .GridExtraLarge ? 4 : (variant == .GridLarge ? 7 : 12))
    for item in items.prefix(limit) {
      try Task.checkCancellation()
      let address: String?
      if item.sourceType == .LOCAL {
        address = item.coverUrl
      } else {
        address = sources[item.sourceType]?.cachedCover(item: item, variant: variant)?.uri.absoluteString
      }
      guard let address, URL(string: address)?.isFileURL == true else { continue }
      do {
        _ = try await loader.load(.init(imageURL: address, variant: variant, density: Float(scale)))
        // A folder takes its colour from its covers.
        if variant == ListFolderArt.variant { _ = await palettes?.swatches(address) }
      } catch {
        try Task.checkCancellation()
        if error is CancellationError { throw error }
        // An unreadable file shouldn't prevent warming the remaining rows.
      }
    }
  }

  @concurrent func library(_ state: AppUiState, catalog: DatabaseRemoteCatalogRepository) async throws {
    let source = state.selectedSource
    let items: [ReadableItem]
    if LibraryPagingFeature.isPageable(state) {
      let page = try await catalog.gridRootsPagingData(
        source: source, sortMode: state.selectedLibrarySortMode, filters: state.selectedLibraryFilters
      ).makeSource()
      items = try await page.load(loadSize: 12).data
    } else {
      let ids = Array((state.coldStartOrderedItemIdsBySource[source] ?? []).prefix(12))
      let rows = try await catalog.getItemsByIds(itemIds: ids)
      let byID = ModelStringMap(rows.filter { $0.sourceType == source }.map { ($0.id, $0) })
      items = ids.compactMap { byID[$0] }
    }
    try await prepare(items, variant: libraryGridCoverImageVariant(gridCellSizeDp: state.libraryGridCellSizeDp))
  }

  @concurrent func lists(_ lists: [UserList], catalog: DatabaseRemoteCatalogRepository) async throws {
    let entries = folderEntries(lists.sorted { $0.lastOpenedAtEpochMillis > $1.lastOpenedAtEpochMillis })
    let ids = entries.filter { $0.sourceType != .LOCAL }.map(\.itemId)
    let rows = try await catalog.getItemsByIds(itemIds: ids)
    let byID = ModelStringMap(rows.map { ($0.id, $0) })
    let books = entries.compactMap { entry in
      entry.sourceType == .LOCAL ? entry.asReadableItem() : byID[entry.itemId]
    }
    try await folderCovers(books)
  }

  /// The first folders of the drawer in its own order, with those of the servers.
  @concurrent func folders(_ drawer: ListsCatalog, books: ModelStringMap<ReadableItem>) async throws {
    let shown = try drawer.overview()
    let lists = shown.pinned + shown.yours + shown.servers.flatMap(\.lists)
    try await folderCovers(folderEntries(lists).map { books[$0.itemId] ?? $0.asReadableItem() })
  }

  private func folderEntries(_ lists: [UserList]) -> [UserListEntry] {
    lists.prefix(Self.folders).flatMap { $0.sortedEntries().prefix(AppListFolderDefaults.covers) }
  }

  private func folderCovers(_ books: [ReadableItem]) async throws {
    try await prepare(books, variant: ListFolderArt.variant, limit: books.count)
  }
}

extension YabaiAppGraph {
  private var screenScale: CGFloat {
    #if os(iOS)
    UIApplication.shared.connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.screen.scale }.first
      ?? UITraitCollection.current.displayScale
    #else
    1
    #endif
  }

  func prepareInitialCovers() {
    let state = owner.uiState
    let warmup = AppCoverWarmup(
      sources: stores.contributions.covers, loader: coverLoader, palettes: palettes, scale: screenScale)
    let catalog = stores.remoteCatalog
    if state.topLevel == .Library {
      owner.prepareCoverSource(state.selectedSource)
      applicationScope.launch { @MainActor [owner] in
        if LibraryPagingFeature.isPageable(state)
          || state.coldStartOrderedItemIdsBySource[state.selectedSource]?.isEmpty == false {
          try await warmup.library(state, catalog: catalog)
        } else {
          // Local imports and first launches may have no saved order yet.
          for await current in Observations({ owner.uiState }) {
            try Task.checkCancellation()
            guard current.selectedSource == state.selectedSource, current.topLevel == .Library else { return }
            if !current.visibleItems.isEmpty {
              let variant = libraryGridCoverImageVariant(gridCellSizeDp: current.libraryGridCellSizeDp)
              try await warmup.prepare(current.visibleItems, variant: variant)
              return
            }
            if current.isSelectedSourceHydrated { return }
          }
        }
      }
    }
    if state.topLevel == .Lists || state.topLevel == .Library {
      applicationScope.launch { @MainActor [lists, owner] in
        // The own lists are there first. Without any, the shelves of the servers end the wait.
        for await (rows, loaded) in Observations({ (lists.lists, lists.shelves != nil) }) {
          try Task.checkCancellation()
          if !rows.isEmpty { try await warmup.lists(rows, catalog: catalog) }
          if !rows.isEmpty || loaded { break }
        }
        // Those of the servers need the saved catalog. Not worth waiting for once the reader is elsewhere.
        for await drawer in Observations({ lists.startDrawer(owner.uiState) }) {
          try Task.checkCancellation()
          switch drawer {
          case .waiting: continue
          case .elsewhere: return
          case .ready(let drawer, let books):
            try await warmup.folders(drawer, books: books)
            return
          }
        }
      }
    }
  }
}
