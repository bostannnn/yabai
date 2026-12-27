import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore

public final class ReaderSessionProgressStoreAdapter: ProgressSyncStore, RemoteCatalogItemRestoring {
  private let readerSessionStore: any ReaderSessionStore
  private let baseline: ModelStringMap<ReaderProgressSnapshot>?

  public init(readerSessionStore: any ReaderSessionStore) {
    self.readerSessionStore = readerSessionStore
    baseline = nil
  }

  private init(pulling store: any ReaderSessionStore) {
    readerSessionStore = store
    baseline = store.progressByItemIdFlow.value
  }

  /// Snapshot before the request. Even a CLEAN position may have just been
  /// uploaded while a stale remote "unread" response was in flight.
  package func forRemotePull() -> ReaderSessionProgressStoreAdapter {
    ReaderSessionProgressStoreAdapter(pulling: readerSessionStore)
  }
  public var isHydratedFlow: ModelFlow<Bool> { readerSessionStore.isHydratedFlow.flow }
  public var progressByItemIdFlow: ModelFlow<ModelStringMap<ProgressSyncSnapshot>> {
    let upstream = readerSessionStore.progressByItemIdFlow
    return ModelFlow {
      // Pull mapping: each subscriber owns its iterator; no forwarding task or constructor work.
      let iterator = ProgressIterator(upstream.makeAsyncIterator())
      return AsyncThrowingStream(unfolding: { try await iterator.next() })
    }
  }
  public func currentProgressByItemId() -> ModelStringMap<ProgressSyncSnapshot> {
    ModelStringMap(
      readerSessionStore.progressByItemIdFlow.value.map {
        ($0.key, $0.value.toProgressSyncSnapshot())
      })
  }
  public func getProgress(item: ReadableItem) -> ProgressSyncSnapshot? {
    readerSessionStore.getProgress(item: item)?.toProgressSyncSnapshot()
  }
  public func saveProgress(
    item: ReadableItem, locator: ProgressSyncLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    if let baseline {
      if let store = readerSessionStore as? RoomReaderSessionStore {
        let replacement = ReaderProgressSnapshot(
          itemId: item.id, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
          percent: locator.percent, isFinished: isFinished, isExplicitUnreadReset: isExplicitUnreadReset,
          syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
        store.applyPulledProgress(
          itemId: item.id, expected: baseline[item.id], replacement: replacement, pageCount: pageCount)
        return
      }
      guard readerSessionStore.getProgress(item: item) == baseline[item.id] else { return }
    }
    readerSessionStore.saveProgress(
      item: item, locator: locator.toReaderLocator(), isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState,
      pageCount: pageCount, updatedAtEpochMillis: updatedAtEpochMillis)
  }
  public func replaceProgressIfCurrent(
    expected: ProgressSyncSnapshot, replacement: ProgressSyncSnapshot?
  ) async throws -> Bool {
    try await readerSessionStore.replaceProgressIfCurrent(
      expected: expected.toReaderProgressSnapshot(),
      replacement: replacement?.toReaderProgressSnapshot())
  }
  public func clearProgress(itemId: String) {
    if let baseline {
      if let store = readerSessionStore as? RoomReaderSessionStore {
        store.applyPulledProgress(
          itemId: itemId, expected: baseline[itemId], replacement: nil, pageCount: nil)
        return
      }
      guard readerSessionStore.progressByItemIdFlow.value[itemId] == baseline[itemId] else { return }
    }
    readerSessionStore.clearProgress(itemId: itemId)
  }
  public func clearLocalReaderPosition(item: ReadableItem) {
    let session = readerSessionStore.getSession(item: item)
    if item.kind == .COMIC {
      readerSessionStore.replaceSession(
        itemId: item.id, replacement: clearComicReaderPosition(session: session))
    }
  }
  public func clearItem(itemId: String) { readerSessionStore.clearItem(itemId: itemId) }
  package func restoreItem(itemId: String) { readerSessionStore.restoreItem(itemId: itemId) }
}

private actor ProgressIterator {
  private var iterator: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>.AsyncIterator
  init(_ iterator: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>.AsyncIterator) {
    self.iterator = iterator
  }
  func next() async throws -> ModelStringMap<ProgressSyncSnapshot>? {
    var current = iterator
    let value = try await current.next(isolation: self)
    iterator = current
    return value.map { ModelStringMap($0.map { ($0.key, $0.value.toProgressSyncSnapshot()) }) }
  }
}
extension ReaderProgressSnapshot {
  fileprivate func toProgressSyncSnapshot() -> ProgressSyncSnapshot {
    ProgressSyncSnapshot(
      itemId: itemId, locatorType: locatorType, page: page, cfi: cfi,
      percent: percent, isFinished: isFinished, isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension ProgressSyncSnapshot {
  fileprivate func toReaderProgressSnapshot() -> ReaderProgressSnapshot {
    ReaderProgressSnapshot(
      itemId: itemId, locatorType: locatorType, page: page, cfi: cfi,
      percent: percent, isFinished: isFinished, isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension ProgressSyncLocator {
  fileprivate func toReaderLocator() -> ReaderLocator {
    ReaderLocator(locatorType: locatorType, page: page, cfi: cfi, percent: percent)
  }
}
