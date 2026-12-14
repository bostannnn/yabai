import CoreModel
import DataRepository
import FeatureReaderCore

/// Missing books are gone only once a complete catalog contains other books from that source.
public func buildPendingRemoteSyncSummary(
  progressByItemId: ModelStringMap<ReaderProgressSnapshot>, journalSnapshot: JournalSnapshot,
  catalogItems: [ReadableItem],
  reachabilityBySource: ModelOrderedMap<SourceType, SourceConnectivityState>,
  attemptsBySource: ModelOrderedMap<SourceType, AppRemoteSyncAttempt>, isCatalogComplete: Bool = false
) -> AppPendingRemoteSyncSummary {
  let catalog = ModelStringMap(catalogItems.lazy.map { ($0.id, $0) })
  let sources = isCatalogComplete ? ModelOrderedSet(catalogItems.lazy.map(\.sourceType)) : []
  return buildPendingRemoteSyncSummary(
    progressByItemId: progressByItemId, journalSnapshot: journalSnapshot, catalog: catalog,
    sources: sources, reachabilityBySource: reachabilityBySource, attemptsBySource: attemptsBySource)
}

func buildPendingRemoteSyncSummary(
  progressByItemId: ModelStringMap<ReaderProgressSnapshot>, journalSnapshot: JournalSnapshot,
  catalog: ModelStringMap<ReadableItem>, sources: ModelOrderedSet<SourceType>,
  reachabilityBySource: ModelOrderedMap<SourceType, SourceConnectivityState>,
  attemptsBySource: ModelOrderedMap<SourceType, AppRemoteSyncAttempt>
) -> AppPendingRemoteSyncSummary {
  var items: [AppPendingRemoteSyncItem] = []
  for progress in progressByItemId.values {
    guard let state = progress.syncState.toPendingRemoteSyncItemState() else { continue }
    let id = progress.itemId
    let book = catalog[id]
    guard let source = book?.sourceType ?? remoteItemSourceType(id).flatMap({
      sources.contains($0) ? $0 : nil
    }), source != .LOCAL else { continue }
    items.append(.init(
      artifact: .PROGRESS, artifactInstanceId: id, itemId: id,
      itemTitle: book?.libraryPrimaryText() ?? journalSnapshot.titleOf(id),
      itemSubtitle: book?.librarySecondaryText(), sourceType: source, state: state,
      updatedAtEpochMillis: progress.updatedAtEpochMillis))
  }
  items += journalSnapshot.entries.compactMap { $0.toPendingRemoteSyncItem(catalog) }
  items += journalSnapshot.sessions.compactMap { $0.toPendingRemoteSyncItem(catalog) }

  var seen = ModelStringSet()
  let sorted = items.filter { item in
    seen.insert([
      item.sourceType.rawValue, item.artifact.rawValue, item.artifactInstanceId,
      item.updatedAtEpochMillis.map(String.init) ?? "", item.state.rawValue,
    ].joined(separator: ":"))
  }.sorted { textLess($0.sortKey, $1.sortKey) }

  var gone: [AppPendingRemoteSyncItem] = []
  var waiting: [AppPendingRemoteSyncItem] = []
  for item in sorted {
    if catalog[item.itemId] == nil && sources.contains(item.sourceType) {
      gone.append(item)
    } else {
      waiting.append(item)
    }
  }
  let groups = SourceType.allCases.compactMap { source -> AppPendingRemoteSyncSourceGroup? in
    let uploads = waiting.filter { $0.sourceType == source }
    guard !uploads.isEmpty else { return nil }
    return .init(
      sourceType: source, connectivityState: reachabilityBySource[source] ?? .Unknown,
      items: uploads, lastAttempt: attemptsBySource[source])
  }
  return .init(groups: groups, goneItems: gone)
}

extension JournalSnapshot {
  fileprivate func titleOf(_ itemId: String) -> String {
    entryByItemId[itemId]?.itemTitle
      ?? sessions.first { textEquals($0.itemId, itemId) }?.itemTitle
      ?? events.first { textEquals($0.itemId, itemId) }?.itemTitle
      ?? "Unknown book"
  }
}

extension ItemJournalEntry {
  fileprivate func toPendingRemoteSyncItem(_ catalog: ModelStringMap<ReadableItem>)
    -> AppPendingRemoteSyncItem?
  {
    guard let state = syncState.toPendingRemoteSyncItemState(), sourceType != .LOCAL else { return nil }
    let book = catalog[itemId]
    return .init(
      artifact: .JOURNAL_ENTRY, artifactInstanceId: itemId, itemId: itemId,
      itemTitle: book?.libraryPrimaryText() ?? itemTitle, itemSubtitle: book?.librarySecondaryText(),
      sourceType: sourceType, state: state, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}

extension JournalReadingSession {
  fileprivate func toPendingRemoteSyncItem(_ catalog: ModelStringMap<ReadableItem>)
    -> AppPendingRemoteSyncItem?
  {
    guard let state = syncState.toPendingRemoteSyncItemState(), sourceType != .LOCAL else { return nil }
    let book = catalog[itemId]
    return .init(
      artifact: .READING_SESSION, artifactInstanceId: id, itemId: itemId,
      itemTitle: book?.libraryPrimaryText() ?? itemTitle, itemSubtitle: book?.librarySecondaryText(),
      sourceType: sourceType, state: state, updatedAtEpochMillis: endedAtEpochMillis)
  }
}
