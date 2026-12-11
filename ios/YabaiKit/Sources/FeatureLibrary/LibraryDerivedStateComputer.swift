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
    h.combine(input.selectedKavitaSeriesKey.map(textKey))
    h.combine(input.selectedStumpSeriesKey.map(textKey))
    h.combine(input.orderedItemScope)
    h.combine(input.selectedLibraryFilters)
    h.combine(textKey(input.selectedLibrarySearchQuery))
    h.combine(input.selectedLibrarySortMode)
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
  let kavitaKey: [UInt16]?
  let stumpKey: [UInt16]?
  let scope: LibraryOrderedItemScope?
  let filters: LibraryFilterState
  let local: ModelStringSet
  let statuses: ModelStringMap<LibraryReadingStatus>
  let pages: ModelStringMap<Int>
}
public final class LibraryDerivedStateComputer: Sendable {
  private struct Caches: Sendable {
    var sourceKey: SourceIndexCacheKey?
    var sourceIndex: LibrarySourceIndex?
    var derived = LibraryLRU<DerivedKey, LibraryDerivedState>(limit: 24)
    var facets = LibraryLRU<FacetsKey, LibraryFilterFacets>(limit: 24)
    var derivedHits = 0
    var facetsHits = 0
    mutating func sourceIndexFor(_ input: LibraryDerivedStateInput) throws -> LibrarySourceIndex {
      let key = SourceIndexCacheKey(libraries: input.libraries, items: input.items)
      if key == sourceKey, let sourceIndex { return sourceIndex }
      let index = try LibrarySourceIndex.build(libraries: input.libraries, items: input.items)
      sourceKey = key
      sourceIndex = index
      return index
    }
    mutating func cachedFacets(
      _ input: LibraryDerivedStateInput, items: [ReadableItem],
      statuses: ModelStringMap<LibraryReadingStatus>, pages: ModelStringMap<Int>
    ) -> LibraryFilterFacets {
      let key = FacetsKey(
        source: sourceKey ?? SourceIndexCacheKey(libraries: input.libraries, items: input.items),
        selectedSource: input.selectedSource,
        kavitaKey: input.selectedKavitaSeriesKey.map(textKey),
        stumpKey: input.selectedStumpSeriesKey.map(textKey), scope: input.orderedItemScope,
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
  private let caches = Mutex(Caches())
  public init() {}
  internal var derivedStateCacheHits: Int { caches.withLock { $0.derivedHits } }
  internal var filterFacetsCacheHits: Int { caches.withLock { $0.facetsHits } }
  public func compute(_ input: LibraryDerivedStateInput) throws -> LibraryDerivedState {
    try caches.withLock { caches in
      let start = LibraryPerfLog.startNanos()
      let index = try LibraryPerfLog.section("derived.sourceIndex") {
        try caches.sourceIndexFor(input)
      }
      let key = DerivedKey(input: input)
      let label =
        "[\(input.selectedSource) sort=\(input.selectedLibrarySortMode) paged=\(input.pagedGridActive)]"
      if let cached = caches.derived.get(key) {
        caches.derivedHits += 1
        LibraryPerfLog.logSince("derived.compute HIT \(label)", start)
        return cached
      }
      let result = makeState(input, index: index, quick: false, caches: &caches)
      caches.derived.put(key, result)
      LibraryPerfLog.logSince("derived.compute MISS \(label)", start)
      return result
    }
  }
  public func computeQuick(_ input: LibraryDerivedStateInput) throws -> LibraryDerivedState {
    try caches.withLock { caches in
      let index = try caches.sourceIndexFor(input)
      return makeState(input, index: index, quick: true, caches: &caches)
    }
  }
  private func makeState(
    _ input: LibraryDerivedStateInput, index: LibrarySourceIndex, quick: Bool, caches: inout Caches
  ) -> LibraryDerivedState {
    let sourceItems = index.sourceItems(input)
    var progress = input.progressByItemId
    if !input.isSeriesBrowseActive, let container = containerFactory(input.selectedSource) {
      progress = progress.overlaidBy(
        buildCompletedRootSeriesProgressByItemId(
          issuesBySeriesKey: index.issueGroupsFor(input.selectedSource), progressByItemId: progress,
          seriesContainerId: container))
    }
    let statuses = ModelStringMap(
      sourceItems.map { ($0.id, readingStatus($0, input: input, index: index, progress: progress)) }
    )
    let pages =
      quick
      ? buildPageCountByItemId(
        input: input, sourceIndex: index, sourceItems: sourceItems, progressByItemId: progress)
      : LibraryPerfLog.section("derived.pageCounts") {
        buildPageCountByItemId(
          input: input, sourceIndex: index, sourceItems: sourceItems, progressByItemId: progress)
      }
    var ratings = ModelStringMap<LibraryRatingBadgeState>()
    for (id, rating) in input.ratingByItemId where progress[id]?.isComplete == true {
      ratings[id] = itemRatingBadgeState(rating)
    }
    if !input.isSeriesBrowseActive, let container = containerFactory(input.selectedSource) {
      ratings.putSeriesAverageRatings(
        issuesBySeriesKey: index.issueGroupsFor(input.selectedSource),
        ratingByItemId: input.ratingByItemId, seriesContainerId: container)
    }
    var availability = RemoteDownloadActionAvailability()
    if !quick {
      var active = input.downloadingRemoteItemIds
      for id in input.downloadingRemoteItemIds {
        if let item = index.itemById(id) {
          active = active.unionWith(index.trackedRemoteDownloadItemIds(item))
        }
      }
      let downloadItems = distinctBy(sourceItems + index.rawSourceItems(input.selectedSource)) {
        textKey($0.id)
      }
      availability = LibraryPerfLog.section(
        "derived.downloadAvailability[roots=\(downloadItems.count)]"
      ) {
        buildRemoteDownloadActionAvailability(
          sourceItems: downloadItems, downloadedItemIds: input.downloadedRemoteItemIds,
          activeDownloadingItemIds: active, actionItemsProvider: index.resolveDownloadActionItems)
      }
    }
    func visible() -> [ReadableItem] {
      buildVisibleLibraryItems(
        sourceItems: sourceItems, filterState: input.selectedLibraryFilters,
        searchQuery: input.selectedLibrarySearchQuery, sortMode: input.selectedLibrarySortMode,
        downloadedRemoteItemIds: input.locallyAvailableRemoteItemIds,
        lastReadAtEpochMillisByItemId: lastReadMap(input, index: index, progress: progress),
        readingStatusByItemId: statuses, pageCountByItemId: pages,
        forceSeriesIssueOrder: input.isSeriesBrowseActive,
        preserveInputOrder: input.orderedItemScope != nil)
    }
    let visibleItems =
      input.pagedGridActive
      ? sourceItems
      : quick
        ? visible()
        : LibraryPerfLog.section(
          "derived.visibleItems.sort[\(input.selectedLibrarySortMode)]", block: visible)
    let facets =
      quick
      ? caches.cachedFacets(input, items: sourceItems, statuses: statuses, pages: pages)
      : LibraryPerfLog.section("derived.facets") {
        caches.cachedFacets(input, items: sourceItems, statuses: statuses, pages: pages)
      }
    return LibraryDerivedState(
      sourceItems: sourceItems, selectedLibraryFilterFacets: facets,
      selectedSourceLibraryTitlesById: index.selectedSourceLibraryTitlesById(input.selectedSource),
      displayProgressByItemId: progress, displayRatingByItemId: ratings, pageCountByItemId: pages,
      remoteDownloadActionAvailability: availability,
      visibleItems: visibleItems, libraryBrowseContextKey: buildLibraryBrowseContextKey(input),
      hasAllBadges: !quick)
  }
}
internal func containerFactory(_ source: SourceType) -> (@Sendable (String) -> String)? {
  switch source {
  case .KAVITA:
    guard let prefix = try? seriesContainerId(sourceType: .KAVITA, seriesKey: "") else { return nil }
    return { prefix + $0 }
  case .STUMP:
    guard let prefix = try? seriesContainerId(sourceType: .STUMP, seriesKey: "") else { return nil }
    return { prefix + $0 }
  default: return nil
  }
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
    switch selectedSource {
    case .KAVITA: selectedKavitaSeriesKey != nil
    case .STUMP: selectedStumpSeriesKey != nil
    default: false
    }
  }
}
private func readingStatus(
  _ item: ReadableItem, input: LibraryDerivedStateInput, index: LibrarySourceIndex,
  progress: ModelStringMap<ItemProgressSummary>
) -> LibraryReadingStatus {
  if !input.isSeriesBrowseActive {
    let source: SourceType? =
      (item.sourceType == .KAVITA && item.isSeriesContainer()) ? .KAVITA : (item.sourceType == .STUMP && item.isSeriesContainer()) ? .STUMP : nil
    if let source, let key = item.remoteId, let issues = index.issueGroupsFor(source)[key],
      !issues.isEmpty
    {
      let values = issues.map { progress[$0.id] }
      if values.allSatisfy({ $0?.isComplete == true }) { return .FINISHED }
      if values.contains(where: { $0?.hasStarted == true || $0?.isComplete == true }) {
        return .IN_PROGRESS
      }
      return .NOT_STARTED
    }
  }
  if progress[item.id]?.isComplete == true { return .FINISHED }
  return progress[item.id]?.hasStarted == true ? .IN_PROGRESS : .NOT_STARTED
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
  let prefix: String
  switch input.selectedSource {
  case .KAVITA:
    if let key = input.selectedKavitaSeriesKey {
      prefix = "kavita:series:\(libraryKeyComponent(key))"
    } else if let scope = input.orderedItemScope {
      prefix = "kavita:ordered:\(libraryKeyComponent(scope.key))"
    } else {
      prefix = "kavita:root"
    }
  case .STUMP:
    prefix =
      input.selectedStumpSeriesKey.map { "stump:series:\(libraryKeyComponent($0))" } ?? "stump:root"
  case .GRIMMORY: prefix = "grimmory:root"
  case .LOCAL: prefix = "local:root"
  }
  return
    "\(prefix):query=\(libraryKeyComponent(input.selectedLibrarySearchQuery))|sort=\(input.selectedLibrarySortMode.rawValue)|filters=\(input.selectedLibraryFilters.keyFragment())"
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
