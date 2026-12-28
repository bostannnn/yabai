import CoreModel
import Foundation
import Synchronization

// Access order, including replacement writes. The keys' equality preserves the original inputs;
// collection hashing is deliberately count-only, per the value-collection mapping in the brief.
internal struct LibraryLRU<Key: Hashable & Sendable, Value: Sendable>: Sendable {
  let limit: Int
  private var values: [Key: Value] = [:]
  private var order: [Key] = []
  mutating func get(_ key: Key) -> Value? {
    guard let value = values[key] else { return nil }
    order.removeAll { $0 == key }
    order.append(key)
    return value
  }
  mutating func put(_ key: Key, _ value: Value) {
    values[key] = value
    order.removeAll { $0 == key }
    order.append(key)
    if order.count > limit { values.removeValue(forKey: order.removeFirst()) }
  }
}
private struct SourceIndexCacheKey: Hashable, Sendable {
  var libraries: [Library]
  var items: [ReadableItem]
  func hash(into hasher: inout Hasher) {
    hasher.combine(libraries.count)
    hasher.combine(items.count)
  }
}
private struct DerivedKey: Hashable, Sendable {
  let input: LibraryDerivedStateInput
  func hash(into h: inout Hasher) {
    h.combine(input.libraries.count)
    h.combine(input.items.count)
    h.combine(input.selectedSource)
    h.combine(input.literalSeriesKeys)
    h.combine(input.orderedItemScope)
    h.combine(input.selectedLibraryFilters)
    h.combine(textKey(input.selectedLibrarySearchQuery))
    h.combine(input.selectedLibrarySortMode)
    h.combine(input.selectedLibrarySortReversed)
    h.combine(input.progressByItemId.count)
    h.combine(input.ratingByItemId)
    h.combine(input.downloadedRemoteItemIds.count)
    h.combine(input.locallyAvailableRemoteItemIds.count)
    h.combine(input.downloadingRemoteItemIds.count)
    h.combine(input.pagedGridActive)
  }
}
private struct FacetsKey: Hashable, Sendable {
  let source: SourceIndexCacheKey
  let selectedSource: SourceType
  let seriesKeys: ModelOrderedMap<SourceType, [UInt16]>
  let scope: LibraryOrderedItemScope?
  let filters: LibraryFilterState
  let local: ModelStringSet
  let statuses: ModelStringMap<LibraryReadingStatus>
  let pages: ModelStringMap<Int>
  func hash(into hasher: inout Hasher) {
    hasher.combine(source)
    hasher.combine(selectedSource)
    hasher.combine(seriesKeys)
    hasher.combine(scope)
    hasher.combine(filters)
    hasher.combine(local.count)
    hasher.combine(statuses.count)
    hasher.combine(pages.count)
  }
}
public final class LibraryDerivedStateComputer: Sendable {
  // One current browse projection. The existing LRUs still handle older views.
  private struct Projection: Sendable {
    let key: LibraryDerivedStateInput
    let base: LibraryDerivedState
    var filtered: [ReadableItem]?
    var search: LibrarySearchIndex?
    var sorted: [ReadableItem]?
    var availability: RemoteDownloadActionAvailability?
  }

  private typealias IndexBuilt = (SourceIndexCacheKey, LibrarySourceIndex) -> Void
  private struct Caches: Sendable {
    var projection: Projection?
    var sourceKey: SourceIndexCacheKey?
    var sourceIndex: LibrarySourceIndex?
    var derived = LibraryLRU<DerivedKey, LibraryDerivedState>(limit: 24)
    var facets = LibraryLRU<FacetsKey, LibraryFilterFacets>(limit: 24)
    var derivedHits = 0
    var facetsHits = 0
    mutating func sourceIndexFor(
      _ input: LibraryDerivedStateInput, onBuild: IndexBuilt
    ) throws -> LibrarySourceIndex {
      let key = SourceIndexCacheKey(libraries: input.libraries, items: input.items)
      if key == sourceKey, let sourceIndex { return sourceIndex }
      let index = try LibrarySourceIndex.build(libraries: input.libraries, items: input.items)
      sourceKey = key
      sourceIndex = index
      onBuild(key, index)
      return index
    }
    mutating func cachedFacets(
      _ input: LibraryDerivedStateInput, items: [ReadableItem],
      statuses: ModelStringMap<LibraryReadingStatus>, pages: ModelStringMap<Int>
    ) -> LibraryFilterFacets {
      let key = FacetsKey(
        source: sourceKey ?? SourceIndexCacheKey(libraries: input.libraries, items: input.items),
        selectedSource: input.selectedSource,
        seriesKeys: input.literalSeriesKeys, scope: input.orderedItemScope,
        filters: input.selectedLibraryFilters, local: input.locallyAvailableRemoteItemIds,
        statuses: statuses, pages: pages)
      if let cached = facets.get(key) {
        facetsHits += 1
        return cached
      }
      let value = buildContextualLibraryFilterFacets(
        items: items, filters: input.selectedLibraryFilters,
        downloadedRemoteItemIds: input.locallyAvailableRemoteItemIds,
        readingStatusProvider: { statuses[$0.id] }, pageCountProvider: { pages[$0.id] })
      facets.put(key, value)
      return value
    }
  }
  private struct Shared: Sendable {
    var generation: UInt64 = 0
    var sourceIndexBuilds = 0
    var mainThreadIndexBuilds = 0
    var caches = Caches()

    mutating func recordIndexBuild() {
      sourceIndexBuilds += 1
      if Thread.isMainThread { mainThreadIndexBuilds += 1 }
    }
  }
  private let shared = Mutex(Shared())

  // Keep the displayed catalog hot for taps until its replacement is ready to publish.
  // Only install the index, never a worker's copy of the projection or LRUs.
  package func prepareSourceIndex(libraries: [Library], items: [ReadableItem])
    -> (@MainActor @Sendable () -> Void)?
  {
    let key = SourceIndexCacheKey(libraries: libraries, items: items)
    let current = shared.withLock { $0.caches.sourceKey }
    guard key != current else { return nil }
    // A failed warm-up leaves normal compute error handling in charge.
    guard let index = try? LibrarySourceIndex.build(libraries: libraries, items: items)
    else { return nil }
    shared.withLock { $0.recordIndexBuild() }
    return { [self] in
      var sourceKey: SourceIndexCacheKey? = key
      var sourceIndex: LibrarySourceIndex? = index
      shared.withLock { state in
        // An older full compute must not replace the new index when it finishes.
        state.generation &+= 1
        swap(&state.caches.sourceKey, &sourceKey)
        swap(&state.caches.sourceIndex, &sourceIndex)
      }
    }
  }

  // The arrays and bounded LRUs are copy-on-write. Even key comparisons can walk a catalog,
  // so do them on a local snapshot. An older worker must not evict a newer tap's projection.
  private func withCaches<T>(_ work: (inout Caches, IndexBuilt) throws -> T) rethrows -> T {
    var (ticket, local) = shared.withLock { state in
      state.generation &+= 1
      return (state.generation, state.caches)
    }
    let result = try work(&local) { key, index in
      // A quick pass can reuse the index even if the full pass is cancelled after this point.
      // Swap so the previous catalog is released outside the lock.
      var sourceKey: SourceIndexCacheKey? = key
      var sourceIndex: LibrarySourceIndex? = index
      shared.withLock { state in
        state.recordIndexBuild()
        guard state.generation == ticket else { return }
        swap(&state.caches.sourceKey, &sourceKey)
        swap(&state.caches.sourceIndex, &sourceIndex)
      }
    }
    shared.withLock { state in
      if state.generation == ticket { swap(&state.caches, &local) }
    }
    return result
  }

  internal enum FullStage { case indexed, facets }
  private let observeFullStage: (@Sendable (FullStage) -> Void)?
  public init() { observeFullStage = nil }
  internal init(observeFullStage: @escaping @Sendable (FullStage) -> Void) {
    self.observeFullStage = observeFullStage
  }
  internal var sourceIndexBuilds: Int { shared.withLock { $0.sourceIndexBuilds } }
  internal var mainThreadIndexBuilds: Int { shared.withLock { $0.mainThreadIndexBuilds } }
  internal var derivedStateCacheHits: Int { shared.withLock { $0.caches.derivedHits } }
  internal var filterFacetsCacheHits: Int { shared.withLock { $0.caches.facetsHits } }
  public func compute(_ input: LibraryDerivedStateInput) throws -> LibraryDerivedState {
    try withCaches { caches, onBuild in
      try Task.checkCancellation()
      let start = LibraryPerfLog.startNanos()
      let index = try LibraryPerfLog.section("derived.sourceIndex") {
        try caches.sourceIndexFor(input, onBuild: onBuild)
      }
      observeFullStage?(.indexed)
      try Task.checkCancellation()
      // sourceIndexFor already compared this catalog by value. Like the facets key,
      // reuse those buffers for both the dictionary lookup and the LRU order scan.
      var keyed = input
      if let source = caches.sourceKey {
        keyed.libraries = source.libraries
        keyed.items = source.items
      }
      let key = DerivedKey(input: keyed)
      let label =
        "[\(input.selectedSource) sort=\(input.selectedLibrarySortMode) paged=\(input.pagedGridActive)]"
      if let cached = caches.derived.get(key) {
        caches.derivedHits += 1
        LibraryPerfLog.logSince("derived.compute HIT \(label)", start)
        return cached
      }
      let result = try makeState(input, index: index, quick: false, caches: &caches)
      try Task.checkCancellation()
      caches.derived.put(key, result)
      LibraryPerfLog.logSince("derived.compute MISS \(label)", start)
      return result
    }
  }
  public func computeQuick(_ input: LibraryDerivedStateInput) throws -> LibraryDerivedState {
    try withCaches { caches, onBuild in
      let index = try caches.sourceIndexFor(input, onBuild: onBuild)
      return try makeState(input, index: index, quick: true, caches: &caches)
    }
  }
  private func makeState(
    _ input: LibraryDerivedStateInput, index: LibrarySourceIndex, quick: Bool, caches: inout Caches
  ) throws -> LibraryDerivedState {
    var key = input
    key.selectedLibrarySearchQuery = ""
    // Paging only chooses whether to bypass the visible-items pipeline.
    key.pagedGridActive = false
    if let source = caches.sourceKey {
      key.libraries = source.libraries
      key.items = source.items
    }
    var projection: Projection
    if let current = caches.projection, current.key == key,
      current.key.progressByItemId.hasSameKeyOrder(as: key.progressByItemId),
      current.key.ratingByItemId.hasSameKeyOrder(as: key.ratingByItemId),
      current.key.downloadingRemoteItemIds.hasSameOrder(as: key.downloadingRemoteItemIds)
    {
      caches.facetsHits += 1
      projection = current
    } else {
      projection = try makeProjection(key, index: index, quick: quick, caches: &caches)
    }
    if !quick { try Task.checkCancellation() }
    var result = projection.base
    let sourceItems = result.sourceItems
    if !quick && projection.availability == nil {
      var active = input.downloadingRemoteItemIds
      for id in input.downloadingRemoteItemIds {
        if let item = index.itemById(id) {
          active = active.unionWith(index.trackedRemoteDownloadItemIds(item))
        }
      }
      let downloadItems = distinctBy(sourceItems + index.rawSourceItems(input.selectedSource)) {
        textKey($0.id)
      }
      try Task.checkCancellation()
      projection.availability = LibraryPerfLog.section(
        "derived.downloadAvailability[roots=\(downloadItems.count)]"
      ) {
        buildRemoteDownloadActionAvailability(
          sourceItems: downloadItems, downloadedItemIds: input.downloadedRemoteItemIds,
          activeDownloadingItemIds: active, actionItemsProvider: index.resolveDownloadActionItems)
      }
    }
    if !quick, let availability = projection.availability {
      result.remoteDownloadActionAvailability = availability
      result.hasAllBadges = true
    }
    if !quick { try Task.checkCancellation() }
    if !input.pagedGridActive {
      result.visibleItems = try LibraryPerfLog.section(
        "derived.visibleItems.sort[\(input.selectedLibrarySortMode)]"
      ) { try visible(input, index: index, projection: &projection, quick: quick) }
    }
    result.libraryBrowseContextKey = buildLibraryBrowseContextKey(input)
    caches.projection = projection
    return result
  }

  private func visible(
    _ input: LibraryDerivedStateInput, index: LibrarySourceIndex, projection: inout Projection, quick: Bool
  ) throws -> [ReadableItem] {
    let base = projection.base
    if projection.filtered == nil {
      projection.filtered = applyLibraryFilters(
        items: base.sourceItems, filters: input.selectedLibraryFilters,
        downloadedRemoteItemIds: input.locallyAvailableRemoteItemIds,
        readingStatusProvider: { base.readingStatusByItemId[$0.id] },
        pageCountProvider: { base.pageCountByItemId[$0.id] ?? $0.libraryPageCount() })
    }
    if !quick { try Task.checkCancellation() }
    let filtered = projection.filtered ?? []
    if nonblank(input.selectedLibrarySearchQuery) != nil {
      let search = projection.search ?? LibrarySearchIndex(filtered)
      if !quick { try Task.checkCancellation() }
      projection.search = search
      let comparator: LibraryItemComparator? =
        input.isSeriesBrowseActive ? { canonicalSeriesIssueComparator($0, $1) } : nil
      return search.matches(
        query: input.selectedLibrarySearchQuery, tieBreaker: comparator,
        preserveInputOrder: input.orderedItemScope != nil)
    }
    if let sorted = projection.sorted { return sorted }
    let sorted = buildVisibleLibraryItems(
      sourceItems: filtered, filterState: .init(), searchQuery: "",
      sortMode: input.selectedLibrarySortMode, sortReversed: input.selectedLibrarySortReversed,
      lastReadAtEpochMillisByItemId: lastReadMap(input, index: index, progress: base.displayProgressByItemId),
      pageCountByItemId: base.pageCountByItemId, forceSeriesIssueOrder: input.isSeriesBrowseActive,
      preserveInputOrder: input.orderedItemScope != nil)
    projection.sorted = sorted
    return sorted
  }

  private func makeProjection(
    _ input: LibraryDerivedStateInput, index: LibrarySourceIndex, quick: Bool, caches: inout Caches
  ) throws -> Projection {
    if !quick { try Task.checkCancellation() }
    let sourceItems = index.sourceItems(input)
    var progress = input.progressByItemId
    if !input.isSeriesBrowseActive, let container = containerFactory(input.selectedSource) {
      progress = progress.overlaidBy(
        buildCompletedRootSeriesProgressByItemId(
          issuesBySeriesKey: index.issueGroupsFor(input.selectedSource), progressByItemId: progress,
          seriesContainerId: container))
    }
    if !quick { try Task.checkCancellation() }
    let statuses = ModelStringMap(
      sourceItems.map { ($0.id, readingStatus($0, input: input, index: index, progress: progress)) }
    )
    if !quick { try Task.checkCancellation() }
    let pages =
      quick
      ? buildPageCountByItemId(
        input: input, sourceIndex: index, sourceItems: sourceItems, progressByItemId: progress)
      : LibraryPerfLog.section("derived.pageCounts") {
        buildPageCountByItemId(
          input: input, sourceIndex: index, sourceItems: sourceItems, progressByItemId: progress)
      }
    if !quick { try Task.checkCancellation() }
    var ratings = ModelStringMap<LibraryRatingBadgeState>()
    for (id, rating) in input.ratingByItemId where progress[id]?.isComplete == true {
      ratings[id] = itemRatingBadgeState(rating)
    }
    if !input.isSeriesBrowseActive, let container = containerFactory(input.selectedSource) {
      ratings.putSeriesAverageRatings(
        issuesBySeriesKey: index.issueGroupsFor(input.selectedSource),
        ratingByItemId: input.ratingByItemId, seriesContainerId: container)
    }
    if !quick { try Task.checkCancellation() }
    let facets =
      quick
      ? caches.cachedFacets(input, items: sourceItems, statuses: statuses, pages: pages)
      : LibraryPerfLog.section("derived.facets") {
        observeFullStage?(.facets)
        return caches.cachedFacets(input, items: sourceItems, statuses: statuses, pages: pages)
      }
    let base = LibraryDerivedState(
      sourceItems: sourceItems, selectedLibraryFilterFacets: facets,
      selectedSourceLibraryTitlesById: index.selectedSourceLibraryTitlesById(input.selectedSource),
      displayProgressByItemId: progress, displayRatingByItemId: ratings, pageCountByItemId: pages,
      readingStatusByItemId: statuses, visibleItems: sourceItems, hasAllBadges: false)
    return Projection(key: input, base: base)
  }
}
internal func containerFactory(_ source: SourceType) -> (@Sendable (String) -> String)? {
  guard source.profile.seriesGrouping != nil,
    let prefix = try? seriesContainerId(sourceType: source, seriesKey: "")
  else { return nil }
  return { prefix + $0 }
}

extension ModelStringMap where Value == LibraryRatingBadgeState {
  mutating func putSeriesAverageRatings(
    issuesBySeriesKey: ModelStringMap<[ReadableItem]>, ratingByItemId: ModelStringMap<Int>,
    seriesContainerId: (String) -> String
  ) {
    for (key, issues) in issuesBySeriesKey {
      if let badge = seriesAverageRatingBadgeState(issues.compactMap { ratingByItemId[$0.id] }) {
        self[seriesContainerId(key)] = badge
      }
    }
  }
}
internal func buildCompletedRootSeriesProgressByItemId(
  issuesBySeriesKey: ModelStringMap<[ReadableItem]>,
  progressByItemId: ModelStringMap<ItemProgressSummary>, seriesContainerId: (String) -> String
) -> ModelStringMap<ItemProgressSummary> {
  var result = ModelStringMap<ItemProgressSummary>()
  for (key, issues) in issuesBySeriesKey where !issues.isEmpty {
    let progress = issues.map { progressByItemId[$0.id] }
    if progress.allSatisfy({ $0?.isComplete == true }) {
      result[seriesContainerId(key)] = ItemProgressSummary(
        label: "Finished", fraction: 1,
        lastReadAtEpochMillis: progress.map { $0?.lastReadAtEpochMillis ?? 0 }.max() ?? 0,
        isFinished: true)
    }
  }
  return result
}
extension LibraryDerivedStateInput {
  var isSeriesBrowseActive: Bool {
    selectedSource.profile.seriesGrouping != nil && selectedSeriesKeys[selectedSource] != nil
  }
}

private func readingStatus(
  _ item: ReadableItem, input: LibraryDerivedStateInput, index: LibrarySourceIndex,
  progress: ModelStringMap<ItemProgressSummary>
) -> LibraryReadingStatus {
  if !input.isSeriesBrowseActive {
    if item.isSeriesContainer(), let key = item.remoteId,
      let issues = index.issueGroupsFor(item.sourceType)[key], !issues.isEmpty
    {
      return seriesReadingStatus(issues.map { progress[$0.id] })
    }
  }
  return progress[item.id].readingStatus()
}
private func lastReadMap(
  _ input: LibraryDerivedStateInput, index: LibrarySourceIndex,
  progress: ModelStringMap<ItemProgressSummary>
) -> ModelStringMap<Int64> {
  if input.selectedLibrarySortMode != .LAST_READ || progress.isEmpty { return [:] }
  var result = ModelStringMap(progress.map { ($0.key, $0.value.lastReadAtEpochMillis) })
  if !input.isSeriesBrowseActive, let container = containerFactory(input.selectedSource) {
    for (key, issues) in index.issueGroupsFor(input.selectedSource) {
      let time =
        issues.map { progress[$0.id]?.lastReadAtEpochMillis ?? Int64.min }.max() ?? Int64.min
      if time > 0 { result[container(key)] = time }
    }
  }
  return result
}
internal func libraryKeyComponent(_ value: String) -> String {
  Data(value.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-", options: .literal)
    .replacingOccurrences(of: "/", with: "_", options: .literal).replacingOccurrences(
      of: "=", with: "", options: .literal)
}
private func buildLibraryBrowseContextKey(_ input: LibraryDerivedStateInput) -> String {
  let source = input.selectedSource
  let sourcePrefix = rootLower(source.rawValue)
  let prefix: String
  if source.profile.seriesGrouping != nil, let key = input.selectedSeriesKeys[source] {
    prefix = "\(sourcePrefix):series:\(libraryKeyComponent(key))"
  } else if source == .KAVITA, let scope = input.orderedItemScope {
    prefix = "\(sourcePrefix):ordered:\(libraryKeyComponent(scope.key))"
  } else {
    prefix = "\(sourcePrefix):root"
  }
  return
    "\(prefix):query=\(libraryKeyComponent(input.selectedLibrarySearchQuery))|sort=\(input.selectedLibrarySortMode.rawValue)\(input.selectedLibrarySortReversed ? "|reversed" : "")|filters=\(input.selectedLibraryFilters.keyFragment())"
}
extension LibraryFilterState {
  fileprivate func keyFragment() -> String {
    func keys(_ set: ModelStringSet) -> String {
      set.sorted { caseInsensitiveCompare($0, $1) < 0 }.map(libraryKeyComponent).joined(
        separator: ",")
    }
    var result =
      "formats=\(formats.map(\.rawValue).sorted(by: textLess).joined(separator: ","));libraries=\(keys(libraries));locations=\(fileLocations.map(\.rawValue).sorted(by: textLess).joined(separator: ","));reading_statuses=\(readingStatuses.map(\.rawValue).sorted(by: textLess).joined(separator: ","))"
    if let pages {
      result +=
        ";pages=\(pages.min.map(String.init) ?? "")-\(pages.max.map(String.init) ?? "")\(pages.includeUnknown ? "+unknown" : "")"
    }
    for (name, values) in [
      ("authors", authors), ("series", series), ("publishers", publishers), ("genres", genres),
      ("tags", tags), ("languages", languages), ("places", places), ("times", times),
      ("moods", moods),
    ] { result += ";\(name)=\(keys(values))" }
    return result
  }
}
