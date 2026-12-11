import CoreModel
import FeatureReaderComics
import FeatureReaderCore

public final class ReaderSessionProgressStoreAdapter: ProgressSyncStore {
  private let readerSessionStore: any ReaderSessionStore
  public init(readerSessionStore: any ReaderSessionStore) {
    self.readerSessionStore = readerSessionStore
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
  public func clearProgress(itemId: String) { readerSessionStore.clearProgress(itemId: itemId) }
  public func clearLocalReaderPosition(item: ReadableItem) {
    let session = readerSessionStore.getSession(item: item)
    if item.kind == .COMIC {
      readerSessionStore.replaceSession(
        itemId: item.id, replacement: clearComicReaderPosition(session: session))
    }
  }
  public func clearItem(itemId: String) { readerSessionStore.clearItem(itemId: itemId) }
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
