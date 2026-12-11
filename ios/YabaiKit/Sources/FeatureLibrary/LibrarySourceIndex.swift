import CoreModel

internal struct LibrarySourceIndex: Hashable, Sendable {
  private var librariesBySource: ModelOrderedMap<SourceType, ModelStringMap<String>>
  private var rawItemsBySource: ModelOrderedMap<SourceType, [ReadableItem]>
  private var rootItemsBySource: ModelOrderedMap<SourceType, [ReadableItem]>
  private var kavitaIssuesBySeriesKey: ModelStringMap<[ReadableItem]>
  private var stumpIssuesBySeriesKey: ModelStringMap<[ReadableItem]>
  private var itemsById: ModelStringMap<ReadableItem>

  func sourceItems(
    selectedSource: SourceType, selectedKavitaSeriesKey: String?, selectedStumpSeriesKey: String?
  ) -> [ReadableItem] {
    switch selectedSource {
    case .KAVITA:
      if let key = selectedKavitaSeriesKey { return kavitaIssuesBySeriesKey[key] ?? [] }
    case .STUMP:
      if let key = selectedStumpSeriesKey { return stumpIssuesBySeriesKey[key] ?? [] }
    default: break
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
      selectedSource: input.selectedSource, selectedKavitaSeriesKey: input.selectedKavitaSeriesKey,
      selectedStumpSeriesKey: input.selectedStumpSeriesKey)
  }
  func selectedSourceLibraryTitlesById(_ source: SourceType) -> ModelStringMap<String> {
    librariesBySource[source] ?? [:]
  }
  func rawSourceItems(_ source: SourceType) -> [ReadableItem] { rawItemsBySource[source] ?? [] }
  func resolveDownloadActionItems(_ item: ReadableItem) -> [ReadableItem] {
    if (item.sourceType == .KAVITA && item.isSeriesContainer()) {
      return item.remoteId.flatMap { kavitaIssuesBySeriesKey[$0] } ?? []
    }
    if (item.sourceType == .STUMP && item.isSeriesContainer()) {
      return item.remoteId.flatMap { stumpIssuesBySeriesKey[$0] } ?? []
    }
    return [item]
  }
  func trackedRemoteDownloadItemIds(_ item: ReadableItem) -> ModelStringSet {
    var ids = ModelStringSet([item.id] + resolveDownloadActionItems(item).map(\.id))
    if let key = (item.sourceType == .KAVITA ? item.seriesGroupKey() : nil),
      let id = try? seriesContainerId(sourceType: .KAVITA, seriesKey: key) { ids.insert(id) }
    if let key = (item.sourceType == .STUMP ? item.seriesGroupKey() : nil),
      let id = try? seriesContainerId(sourceType: .STUMP, seriesKey: key) { ids.insert(id) }
    return ids
  }
  func itemById(_ id: String) -> ReadableItem? { itemsById[id] }
  func issueGroupsFor(_ source: SourceType) -> ModelStringMap<[ReadableItem]> {
    switch source {
    case .KAVITA: kavitaIssuesBySeriesKey
    case .STUMP: stumpIssuesBySeriesKey
    default: [:]
    }
  }
  static func build(libraries: [Library], items: [ReadableItem]) throws -> Self {
    var titles = ModelOrderedMap<SourceType, ModelStringMap<String>>()
    for library in libraries {
      titles[library.sourceType, default: [:]][library.id] = library.title
    }
    var raw = ModelOrderedMap<SourceType, [ReadableItem]>()
    for item in items { raw[item.sourceType, default: []].append(item) }
    let kavita = try deriveSeriesGrouping(sourceType: .KAVITA, items: raw[.KAVITA] ?? [])
    let stump = try deriveSeriesGrouping(sourceType: .STUMP, items: raw[.STUMP] ?? [])
    return Self(
      librariesBySource: titles, rawItemsBySource: raw,
      rootItemsBySource: [
        .KAVITA: kavita.rootItems, .STUMP: stump.rootItems, .GRIMMORY: raw[.GRIMMORY] ?? [],
        .LOCAL: raw[.LOCAL] ?? [],
      ],
      kavitaIssuesBySeriesKey: kavita.issuesBySeriesKey,
      stumpIssuesBySeriesKey: stump.issuesBySeriesKey,
      itemsById: ModelStringMap(items.map { ($0.id, $0) }))
  }
}
