import CoreModel
import FeatureLibrary

extension Array where Element == ReadableItem {
  public func withSeriesIssues(catalog: [ReadableItem]) throws -> [ReadableItem] {
    let series = ModelStringSet(filter { $0.isSeriesContainer() }.map(\.id))
    guard !series.isEmpty else { return self }
    var issues = ModelStringMap<[ReadableItem]>()
    for item in catalog {
      guard let key = item.seriesGroupKey() else { continue }
      let id = try seriesContainerId(sourceType: item.sourceType, seriesKey: key)
      if series.contains(id) { issues[id, default: []].append(item) }
    }
    let expanded = flatMap { item in
      series.contains(item.id) ? (issues[item.id] ?? []).sortedInCanonicalSeriesIssueOrder() : [item]
    }
    return distinctBy(expanded) { textKey($0.id) }
  }
}

public struct AddingChange: Hashable, Sendable {
  public let added: [ReadableItem]
  public let removed: [ReadableItem]
}

public func addingChange(
  picked: [ReadableItem], shown: [ReadableItem], inList: ModelStringSet, catalog: [ReadableItem]
) throws -> AddingChange {
  let ids = ModelStringSet(picked.map(\.id))
  return AddingChange(
    added: try picked.withSeriesIssues(catalog: catalog).filter { !inList.contains($0.id) },
    removed: shown.filter { inList.contains($0.id) && !ids.contains($0.id) })
}

extension UserList {
  public var takesBooksByHand: Bool {
    isEditable && [.User, .WantToRead, .ServerShelf, .ServerReadingList].contains(kind)
  }
  public var changesInFilters: Bool { smart?.filter != nil && server == nil }
  public var canDeleteInEditor: Bool { kind == .User || kind == .Smart || server != nil }
  public var canMoveBooks: Bool { kind != .ServerShelf && kind != .ServerCollection }

  public func changingBooks(_ picked: ModelStringSet, remove: Bool) -> UserListDraft {
    var draft = toDraft()
    let others = draft.itemIds.filter { !picked.contains($0) }
    if remove {
      draft.itemIds = others
      for id in picked { draft.removedItemIds.insert(id) }
    } else {
      draft.itemIds = draft.itemIds.filter(picked.contains) + others
      draft.order = .Custom
    }
    return draft
  }

  public func downloadLine(
    itemsById: ModelStringMap<ReadableItem>, progress: ModelStringMap<ItemProgressSummary>,
    onDevice: ModelStringSet
  ) throws -> String? {
    guard kind == .User || kind == .WantToRead else { return nil }
    return try keepDownloadedLine(nextToKeepDownloaded(itemsById, progress), onDevice, keeping: keepNextDownloaded)
  }
}

extension ListRules {
  public func forMagicShelf() -> ListRules {
    var result = self
    result.rules.removeAll { $0.field == .Source }
    return result
  }
}

public func smartSpecFromFilters(
  _ filters: LibraryFilterState, source: SourceType, sourceItems: [ReadableItem]
) -> SmartListSpec {
  SmartListSpec(
    rules: filters.toListRules(
      source, placeTags: { libraryPlaceTags($0, sourceItems) },
      timeTags: { libraryTimeTags($0, sourceItems) }),
    filter: SmartListFilter(sourceType: source, filters: filters))
}

extension ModelOrderedMap where Key == SourceType, Value == LibraryTagSorting {
  public func tagKindOf(_ tag: String) -> LibraryTagKind {
    values.lazy.map { $0.kindOf(tag) }.first { $0 != .THEME } ?? .THEME
  }
}
