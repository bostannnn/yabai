import AppCore
import CoreModel
import DataKavita
import FeatureReaderCore
import FeatureReaderEPUB

private let kavitaItemIdPrefix = SourceType.KAVITA.remoteItemId("")

@discardableResult
func pushDirtyKavitaProgress(
  api: any KavitaApi, tokens: KavitaRunTokens, items: [ReadableItem],
  readerSessionStore: any ReaderSessionStore, itemsAreWholeCatalog: Bool
) async throws -> [any Error] {
  let itemById = ModelStringMap(items.map { ($0.id, $0) })
  return try await pushDirtyProgress(readerSessionStore: readerSessionStore) { progress in
    guard literalPrefix(progress.itemId, kavitaItemIdPrefix) else { return .leave }
    guard let item = itemById[progress.itemId] else {
      return progress.planForChapterNotInBatch(itemsAreWholeCatalog: itemsAreWholeCatalog)
    }
    guard let chapterId = item.remoteId else { return .leave }
    return .push(push: {
      try await tokens.run { token, _ in
        let remote = try await api.getProgress(accessToken: token, chapterId: chapterId)
          .toReadingProgress(itemId: item.id, pageCount: item.pageCount)
        if let newer = progress.newerServerCopy(
          remote: remote, localRefinesRemote: kavitaLocalRefinesRemote)
        {
          return .serverNewer(serverCopy: newer)
        }
        let page = progress.isExplicitUnreadReset ? 0 : progress.kavitaPageNum(item: item)
        var update = item.toKavitaProgressUpdate(
          page: page, isFinished: progress.isFinished,
          updatedAtEpochMillis: progress.updatedAtEpochMillis)
        if update == nil {
          update = try await api.getChapterInfo(accessToken: token, chapterId: chapterId)
            .toProgressUpdate(
              item: item, page: page, isFinished: progress.isFinished,
              updatedAtEpochMillis: progress.updatedAtEpochMillis)
        }
        guard let update else { return .skipped }
        try Task.checkCancellation()
        guard readerSessionStore.getProgress(item: item) == progress else { return .skipped }
        try await api.updateProgress(accessToken: token, progress: update)
        return .pushed
      }
    })
  }
}

extension ReaderProgressSnapshot {
  fileprivate func planForChapterNotInBatch(itemsAreWholeCatalog: Bool) -> ProgressPushPlan {
    guard itemsAreWholeCatalog else { return .leave }
    var clean = self
    clean.syncState = .CLEAN
    return .settleLocally(replacement: isExplicitUnreadReset ? nil : clean)
  }

  // Readium positions are not Kavita chapter indices. Older locators only have a percentage.
  func kavitaPageNum(item: ReadableItem) -> Int {
    guard item.format == .EPUB, locatorType != .PAGE else { return page ?? 0 }
    if let chapter = epubReadingOrderIndexOf(cfi) { return chapter }
    guard let count = item.pageCount, count > 0, let percent else { return 0 }
    return clamped(kotlinInt(percent * Double(count)), 0, count - 1)
  }
}

func kavitaLocalRefinesRemote(local: ProgressSyncSnapshot, remote: ReadingProgress?) -> Bool {
  if local.isFinished || local.isExplicitUnreadReset || remote?.isFinished == true { return false }
  if local.locatorType == .PAGE { return remote == nil && local.page == 0 }
  guard local.locatorType == .CFI, let chapter = epubReadingOrderIndexOf(local.cfi) else {
    return false
  }
  guard let remote else { return chapter == 0 }
  return remote.locatorType == .PAGE && remote.page == chapter
}
