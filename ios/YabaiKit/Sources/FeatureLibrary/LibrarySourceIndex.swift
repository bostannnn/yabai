import CoreModel

internal struct LibrarySourceIndex: Hashable, Sendable {
  private var librariesBySource: ModelOrderedMap<SourceType, ModelStringMap<String>>
  private var rawItemsBySource: ModelOrderedMap<SourceType, [ReadableItem]>
  private var rootItemsBySource: ModelOrderedMap<SourceType, [ReadableItem]>
  private var issuesBySource: ModelOrderedMap<SourceType, ModelStringMap<[ReadableItem]>>
  private var itemsById: ModelStringMap<ReadableItem>

  func sourceItems(
    selectedSource: SourceType, selectedSeriesKeys: ModelOrderedMap<SourceType, String>
  ) -> [ReadableItem] {
    if let key = selectedSeriesKeys[selectedSource], selectedSource.profile.seriesGrouping != nil {
      return issueGroupsFor(selectedSource)[key] ?? []
    }
    return rootItemsBySource[selectedSource] ?? []
  }
  func sourceItems(_ input: LibraryDerivedStateInput) -> [ReadableItem] {
    if let scope = input.orderedItemScope {
      return distinctBy(
        scope.itemIds.compactMap(itemById).filter { $0.sourceType == input.selectedSource }
      ) { textKey($0.id) }
    }
    return sourceItems(
      selectedSource: input.selectedSource, selectedSeriesKeys: input.selectedSeriesKeys)
  }
  func selectedSourceLibraryTitlesById(_ source: SourceType) -> ModelStringMap<String> {
    librariesBySource[source] ?? [:]
  }
  func rawSourceItems(_ source: SourceType) -> [ReadableItem] { rawItemsBySource[source] ?? [] }
  func resolveDownloadActionItems(_ item: ReadableItem) -> [ReadableItem] {
    if item.isSeriesContainer() {
      return item.remoteId.flatMap { issueGroupsFor(item.sourceType)[$0] } ?? []
    }
    return [item]
  }
  func trackedRemoteDownloadItemIds(_ item: ReadableItem) -> ModelStringSet {
    var ids = ModelStringSet([item.id] + resolveDownloadActionItems(item).map(\.id))
    if let key = item.seriesGroupKey(), let container = containerFactory(item.sourceType) {
      ids.insert(container(key))
    }
    return ids
  }
  func itemById(_ id: String) -> ReadableItem? { itemsById[id] }
  func issueGroupsFor(_ source: SourceType) -> ModelStringMap<[ReadableItem]> {
    issuesBySource[source] ?? [:]
  }
  static func build(libraries: [Library], items: [ReadableItem]) throws -> Self {
    var titles = ModelOrderedMap<SourceType, ModelStringMap<String>>()
    for library in libraries {
      titles[library.sourceType, default: [:]][library.id] = library.title
    }
    var raw = ModelOrderedMap<SourceType, [ReadableItem]>()
    for item in items { raw[item.sourceType, default: []].append(item) }
    var roots = ModelOrderedMap<SourceType, [ReadableItem]>()
    var issues = ModelOrderedMap<SourceType, ModelStringMap<[ReadableItem]>>()
    for source in SourceType.allCases {
      let items = raw[source] ?? []
      if source.profile.seriesGrouping == nil {
        roots[source] = items
      } else {
        let grouping = try deriveSeriesGrouping(sourceType: source, items: items)
        roots[source] = grouping.rootItems
        issues[source] = grouping.issuesBySeriesKey
      }
    }
    return Self(
      librariesBySource: titles, rawItemsBySource: raw, rootItemsBySource: roots,
      issuesBySource: issues, itemsById: ModelStringMap(items.lazy.map { ($0.id, $0) }))
  }
}
