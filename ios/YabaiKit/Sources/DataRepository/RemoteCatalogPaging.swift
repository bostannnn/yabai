import CoreDatabase
import CoreModel
import GRDB

public protocol LibraryGridPager: Sendable {
  func gridRootsPagingData(
    source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) -> LibraryGridRootsPaging
  func alphabetSections(source: SourceType, sortMode: LibrarySortMode) -> ModelFlow<
    [LibraryAlphabetSection]
  >
  func orderedGridRootIds(source: SourceType, sortMode: LibrarySortMode, limit: Int) async throws
    -> [String]
  func rebuildGridRootsIfEmpty() async throws
}

extension LibraryGridPager {
  public func gridRootsPagingData(source: SourceType, sortMode: LibrarySortMode)
    -> LibraryGridRootsPaging
  {
    gridRootsPagingData(source: source, sortMode: sortMode, filters: LibraryFilterState())
  }
}

/// Explicit Paging 3 configuration. nil represents MAX_SIZE_UNBOUNDED / COUNT_UNDEFINED.
public struct LibraryGridPagingConfig: Hashable, Sendable {
  public let pageSize: Int
  public let prefetchDistance: Int
  public let enablePlaceholders: Bool
  public let initialLoadSize: Int
  public let maxSize: Int?
  public let jumpThreshold: Int?

  init(sortMode: LibrarySortMode) {
    let rail = sortMode.isRailSort()
    pageSize = GRID_PAGE_SIZE
    prefetchDistance = GRID_PAGE_SIZE
    enablePlaceholders = rail
    initialLoadSize = GRID_PAGE_SIZE * 3
    maxSize = rail ? RAIL_SORT_MAX_LOADED_ROOTS : nil
    jumpThreshold = rail ? GRID_PAGE_SIZE * 3 : nil
  }
}

/// The screen owns windowing. Each generation is single-use: register invalidations, consume its
/// initial generation, and call makeSource again after a subsequent invalidation.
public struct LibraryGridRootsPaging: Sendable {
  public let config: LibraryGridPagingConfig
  private let factory: @Sendable () async throws -> LibraryGridPagingSource

  init(
    config: LibraryGridPagingConfig,
    factory: @escaping @Sendable () async throws -> LibraryGridPagingSource
  ) {
    self.config = config
    self.factory = factory
  }
  public func makeSource() async throws -> LibraryGridRootsPagingSource {
    try await LibraryGridRootsPagingSource(source: factory())
  }
}

public struct LibraryGridRootsPage: Sendable {
  public let data: [ReadableItem]
  public let prevKey: Int?
  public let nextKey: Int?
  public let itemsBefore: Int
  public let itemsAfter: Int
}

public struct LibraryGridRootsPagingSource: Sendable {
  fileprivate let source: LibraryGridPagingSource
  public func load(key: Int? = nil, loadSize: Int) async throws -> LibraryGridRootsPage {
    let page = try await source.load(key: key, loadSize: loadSize)
    return LibraryGridRootsPage(
      data: try page.data.map { entity in
        guard let item = entity.toDomainOrNull() else { throw UnknownPagedSource() }
        return item
      }, prevKey: page.prevKey, nextKey: page.nextKey,
      itemsBefore: page.itemsBefore, itemsAfter: page.itemsAfter)
  }
  public func invalidations() -> AsyncValueObservation<Void> { source.invalidations() }
}

extension LibrarySortMode {
  fileprivate func isRailSort() -> Bool {
    switch self {
    case .TITLE, .AUTHOR, .SERIES: return true
    case .DATE_ADDED, .LAST_READ, .ISSUE_COUNT, .PAGES: return false
    }
  }
}

private let GRID_PAGE_SIZE = 60
private let RAIL_SORT_MAX_LOADED_ROOTS = GRID_PAGE_SIZE * 6

private struct UnknownPagedSource: Error {}
