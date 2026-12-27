import CoreCommon
import CoreModel
import Observation

/// Publish the grid and its selection order together. The reader keeps the original order.
struct LibrarySeriesGrid {
  var kind: LibrarySeriesKind?
  var unreadFirst: Bool
  var items: [ReadableItem]?
  var selection: [ReadableItem]
}

private struct SeriesMembership: Sendable {
  let source: [ReadableItem]
  let canonical: [ReadableItem]
  let kind: LibrarySeriesKind
  let container: ReadableItem?
}

/// The server can deliver the same membership in a new array during a search or progress update.
/// Keep both the comparison and the natural-number sort off the main actor.
private actor SeriesCatalog {
  private var last: SeriesMembership?

  func membership(_ issues: [ReadableItem], source: SourceType, key: String) throws -> SeriesMembership {
    try Task.checkCancellation()
    if let last, last.source == issues { return last }
    let canonical = issues.sortedInCanonicalSeriesIssueOrder()
    let result = SeriesMembership(source: issues, canonical: canonical,
      kind: librarySeriesKind(issues: issues),
      container: try? buildSeriesContainer(sourceType: source, seriesKey: key, issues: issues))
    last = result
    return result
  }
}

/// One visit owns the fold from the restored key through the first and all subsequent results.
@MainActor @Observable public final class LibrarySeriesPageState {
  package let downloads: LibrarySeriesDownloads
  public let screen: LibraryScreenState
  public let page = LibraryFoldPage(leadingRoom: foldBackRoom)
  public private(set) var series: ReadableItem?
  public private(set) var issues: [ReadableItem] = []
  private let key: String
  private let scope: TaskScope
  private let catalog = SeriesCatalog()
  @ObservationIgnored private var work: Task<Void, Error>?

  package init(key: String, screen: LibraryScreenState, scope: TaskScope) {
    downloads = LibrarySeriesDownloads(scope: scope)
    self.key = key
    self.screen = screen
    self.scope = scope
    page.update(.init(isLoading: true, keepFront: false, description: "Issues"))
  }

  @discardableResult
  package func update(
    issues: [ReadableItem], input: LibraryScreenInput, unreadFirst: Bool,
    queued: ModelStringSet? = nil,
    readingTimeLeftMillis: @escaping @Sendable (ReadableItem, ItemProgressSummary) -> Int64? = { _, _ in nil }
  ) -> Task<Void, Error> {
    work?.cancel()
    let previous = screen.input
    let visible = input.items
    let searching = nonblank(input.searchQuery) != nil
    let pending = issues.isEmpty && input.isLoadingSource
    let keepGrid = !pending && textEquals(previous.browseContextKey, input.browseContextKey)
      && previous.filters == input.filters && textEquals(previous.searchQuery, input.searchQuery)
    var next = input
    next.foldPage = page
    next.catalogKind = nil
    next.searchPool = []
    next.showSortControl = false
    next.preferIssueLabels = true
    // Until issues are drawn there is nothing to disagree with, and restored picks need the new list.
    let kept = keepGrid ? previous.seriesGrid.flatMap { grid in grid.items.map { (items: $0, selection: grid.selection) } } : nil
    next.seriesGrid = .init(kind: previous.seriesGrid?.kind, unreadFirst: unreadFirst,
                            items: kept?.items, selection: kept?.selection ?? visible)
    page.read = screen.callbacks.onItemSelected
    page.details = input.actionContext.onOpenItemPage
    screen.update(next)
    if pending {
      series = nil
      self.issues = []
      page.update(.init(isLoading: true, keepFront: false, description: "Issues"))
    }

    if pending || queued == nil { downloads.replace(nil) }
    if input.sourceUnreachable { downloads.dismiss() }
    let previousBatch = downloads.batch
    let local = input.actionContext.locallyAvailableItemIds
    let active = input.actionContext.downloadingItemIds
    let displayed = next.seriesGrid?.items
    let selection = next.seriesGrid?.selection
    let displayedKind = next.seriesGrid?.kind
    let progress = input.actionContext.progressByItemId
    let pages = input.pageCounts
    let source = input.source
    let loading = input.isLoadingSource
    let task = scope.launch { [weak self, catalog, key] in
      guard !pending else { return }
      let membership = try await catalog.membership(issues, source: source, key: key)
      try Task.checkCancellation()
      let pile = librarySeriesPile(issues: membership.canonical, progressByItemId: progress,
        isLoading: loading, pageCountByItemId: pages, readingTimeLeftMillis: readingTimeLeftMillis)
      let grid = librarySeriesGrid(visible: visible, progressByItemId: progress,
                                   unreadFirst: unreadFirst, searching: searching)
      let batch = queued.map { queued in
        let missing = librarySeriesMissing(issues: issues, progress: progress, onDevice: local)
        let result = librarySeriesDownloadBatch(missing: missing, queued: queued, active: active)
        return SeriesDownloadBatch(items: result.items, active: result.active, kind: membership.kind)
      }
      let batchChanged = batch != previousBatch
      let gridChanged = displayedKind != membership.kind || displayed != grid || selection != visible
      try await MainActor.run {
        try Task.checkCancellation()
        guard let self else { return }
        if batchChanged { self.downloads.replace(batch) }
        self.series = membership.container
        self.issues = membership.canonical
        self.page.update(pile)
        if gridChanged { self.screen.showGrid(grid, selection: visible, kind: membership.kind) }
      }
    }
    work = task
    return task
  }
}
