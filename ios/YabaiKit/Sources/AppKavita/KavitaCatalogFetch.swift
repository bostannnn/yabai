import CoreDatabase
import CoreModel
import DataKavita
import DataRepository
import Foundation

struct KavitaCatalogFetchPlan: Hashable, Sendable {
  let entries: [KavitaChapterCatalogEntry]
}

struct KavitaFastCatalogDeltaPlan: Hashable, Sendable {
  let libraries: [Library]
  let changedEntries: [KavitaChapterCatalogEntry]
  let currentItems: [ReadableItem]
  let upsertItems: [ReadableItem]
  let removeItemIds: ModelStringSet
  let syncGroups: [RemoteCatalogSyncGroupEntity]
  let removeSyncGroupIds: ModelStringSet
}

extension KavitaCatalogSyncService {
  func fetchKavitaCatalog(
    api: any KavitaApi, tokens: KavitaRunTokens, libraries: [Library], series: [KavitaSeriesEntry],
    onProgress: @escaping @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> KavitaCatalogFetchPlan {
    try await KavitaCatalogFetchPlan(
      entries: fetchSeriesEntries(
        api: api, tokens: tokens, series: series, onProgress: onProgress))
  }
}

func selectChangedKavitaSeries(
  series: [KavitaSeriesEntry], existingSyncGroups: [RemoteCatalogSyncGroup],
  recentlyUpdatedSeries: [KavitaSeriesUpdateEntry]
) -> [KavitaSeriesEntry] {
  let existing = ModelStringMap(existingSyncGroups.map { ($0.groupId, $0) })
  let markers = KavitaRecentUpdateMarkers(recentlyUpdatedSeries)
  return series.filter { entry in
    let groupId = entry.kavitaCatalogSyncGroupId()
    guard let saved = existing[groupId] else { return true }
    let marker = markers.markerFor(entry: entry, groupId: groupId)
    return !textEquals(
      saved.fingerprint, entry.kavitaCatalogFingerprint(recentUpdateMarker: marker))
  }
}

func buildKavitaFastCatalogDeltaPlan(
  libraries: [Library], series: [KavitaSeriesEntry], existingItems: [ReadableItem],
  existingSyncGroups: [RemoteCatalogSyncGroup], changedSeries: [KavitaSeriesEntry],
  changedEntries: [KavitaChapterCatalogEntry], recentlyUpdatedSeries: [KavitaSeriesUpdateEntry],
  nowEpochMillis: Int64
) -> KavitaFastCatalogDeltaPlan {
  let currentGroupIds = ModelStringSet(series.map { $0.kavitaCatalogSyncGroupId() })
  let existingGroupIds = ModelStringSet(existingSyncGroups.map(\.groupId))
  let changedGroupIds = ModelStringSet(changedSeries.map { $0.kavitaCatalogSyncGroupId() })
  let changedItems = changedEntries.map(\.item)
  let changedIds = ModelStringSet(changedItems.map(\.id))

  // Every existing item's group participates in removal, even when it has no stored sync group.
  let removeItemIds = ModelStringSet(
    existingItems.compactMap { item -> String? in
      guard let group = item.kavitaCatalogSyncGroupId() else { return nil }
      if !currentGroupIds.contains(group)
        || (changedGroupIds.contains(group) && !changedIds.contains(item.id))
      {
        return item.id
      }
      return nil
    })
  var current = ModelStringMap<ReadableItem>()
  for item in existingItems where !removeItemIds.contains(item.id) {
    if let group = item.kavitaCatalogSyncGroupId(), changedGroupIds.contains(group) { continue }
    current[item.id] = item
  }
  for item in changedItems { current[item.id] = item }
  return KavitaFastCatalogDeltaPlan(
    libraries: libraries, changedEntries: changedEntries, currentItems: current.values,
    upsertItems: changedItems, removeItemIds: removeItemIds,
    syncGroups: buildKavitaSeriesSyncGroups(
      series: series, recentlyUpdatedSeries: recentlyUpdatedSeries, nowEpochMillis: nowEpochMillis),
    removeSyncGroupIds: ModelStringSet(existingGroupIds.filter { !currentGroupIds.contains($0) }))
}

extension KavitaFastCatalogDeltaPlan {
  func itemsNeedingProgressPull() -> [ReadableItem] {
    let ids = ModelStringSet(changedEntries.map(\.item.id))
    return currentItems.filter { !ids.contains($0.id) }
  }

  func progressEntriesForFastSync(remoteProgressEntries: [KavitaChapterCatalogEntry])
    -> [KavitaChapterCatalogEntry]
  {
    var entries = ModelStringMap(changedEntries.map { ($0.item.id, $0) })
    for entry in remoteProgressEntries { entries[entry.item.id] = entry }
    return currentItems.map {
      entries[$0.id] ?? $0.toFastSyncProgressEntry(progress: nil, progressWasFetched: false)
    }
  }
}

extension ReadableItem {
  func toFastSyncProgressEntry(progress: ReadingProgress?, progressWasFetched: Bool)
    -> KavitaChapterCatalogEntry
  {
    KavitaChapterCatalogEntry(
      item: self, progress: progress, isExplicitUnreadReset: progressWasFetched && progress == nil)
  }

  func kavitaCatalogSyncGroupId() -> String? {
    guard sourceType == .KAVITA, let series = nonblank(remoteFileType) else { return nil }
    return "\(libraryId)::\(series)"
  }
}

func buildKavitaSeriesSyncGroups(
  series: [KavitaSeriesEntry], recentlyUpdatedSeries: [KavitaSeriesUpdateEntry] = [],
  nowEpochMillis: Int64
) -> [RemoteCatalogSyncGroupEntity] {
  let markers = KavitaRecentUpdateMarkers(recentlyUpdatedSeries)
  return series.map { entry in
    let groupId = entry.kavitaCatalogSyncGroupId()
    return RemoteCatalogSyncGroupEntity(
      sourceType: SourceType.KAVITA.rawValue, groupId: groupId,
      libraryId: SourceType.KAVITA.remoteLibraryId(entry.libraryId),
      fingerprint: entry.kavitaCatalogFingerprint(
        recentUpdateMarker: markers.markerFor(entry: entry, groupId: groupId)),
      updatedAtEpochMillis: nowEpochMillis)
  }
}

private let fieldSeparator = "\u{001F}"
private let listSeparator = "\u{001E}"

private struct KavitaRecentUpdateMarkers {
  let byGroupId: ModelStringMap<String>
  let bySeriesId: ModelStringMap<String>

  init(_ updates: [KavitaSeriesUpdateEntry]) {
    var groups = ModelStringMap<[String]>()
    var series = ModelStringMap<[String]>()
    for update in updates {
      let fields = [
        update.seriesId, update.libraryId ?? "", update.createdAtEpochMillis.map(String.init) ?? "",
        update.chapterId ?? "", update.volumeId ?? "", update.count.map(String.init) ?? "",
      ]
      let part = fields.joined(separator: fieldSeparator)
      if let library = nonblank(update.libraryId) {
        let group = "\(SourceType.KAVITA.remoteLibraryId(library))::\(update.seriesId)"
        groups[group, default: []].append(part)
      } else {
        series[update.seriesId, default: []].append(part)
      }
    }
    func stableMarkerMap(_ grouped: ModelStringMap<[String]>) -> ModelStringMap<String> {
      ModelStringMap(
        grouped.map { key, values in
          (key, distinctText(values).sorted(by: textLess).joined(separator: listSeparator))
        })
    }
    byGroupId = stableMarkerMap(groups)
    bySeriesId = stableMarkerMap(series)
  }

  func markerFor(entry: KavitaSeriesEntry, groupId: String) -> String? {
    byGroupId[groupId] ?? bySeriesId[entry.id]
  }
}

extension KavitaSeriesEntry {
  func kavitaCatalogSyncGroupId() -> String {
    "\(SourceType.KAVITA.remoteLibraryId(libraryId))::\(id)"
  }

  fileprivate func kavitaCatalogFingerprint(recentUpdateMarker: String?) -> String {
    var cover = coverUrl ?? ""
    for separator in ["&apiKey=", "?apiKey="] {
      if let range = cover.range(of: separator, options: .literal) {
        cover = String(cover[..<range.lowerBound])
      }
    }
    var fields = [
      "v4", id, libraryId, title, format.rawValue, pages.map(String.init) ?? "",
      addedAtEpochMillis.map(String.init) ?? "",
      lastChapterAddedAtEpochMillis.map(String.init) ?? "",
      cover,
    ]
    for list in [writers, pencillers, publishers, genres, tags, languages] {
      let sorted = list.map(trimmed).filter { !$0.isEmpty }.sorted {
        caseInsensitiveCompare($0, $1) < 0
      }
      fields.append(sorted.joined(separator: listSeparator))
    }
    if let pagesRead, pagesRead > 0 {
      fields += ["read", String(pagesRead), latestReadDate ?? ""]
    }
    if let marker = nonblank(recentUpdateMarker) { fields += ["recent", marker] }
    return fields.joined(separator: fieldSeparator)
  }
}
