import CoreModel
import DataRepository
import Foundation
import Synchronization

public final class DownloadedRemoteComicArchiveEntryCache: Sendable {
  private let pageEntryNamesByItemId = Mutex<[[UInt16]: [String]]>([:])
  public init() {}
  public func get(itemId: String) -> [String]? { pageEntryNamesByItemId.withLock { $0[textKey(itemId)] } }
  public func put(itemId: String, entryNames: [String]) { pageEntryNamesByItemId.withLock { $0[textKey(itemId)] = entryNames } }
  public func invalidate(itemId: String) { _ = pageEntryNamesByItemId.withLock { $0.removeValue(forKey: textKey(itemId)) } }
}
public final class DownloadedRemoteComicEntryCacheCoordinator: Sendable {
  private let archiveEntryCache: DownloadedRemoteComicArchiveEntryCache
  private let entryLoadMutex = AsyncMutex()
  private let generationByItemId = Mutex<[[UInt16]: Int32]>([:])
  public init(archiveEntryCache: DownloadedRemoteComicArchiveEntryCache) { self.archiveEntryCache = archiveEntryCache }
  public func entryNamesFor(itemId: String, loadEntryNames: @Sendable () async throws -> [String]) async throws -> [String] {
    if let cached = archiveEntryCache.get(itemId: itemId), !cached.isEmpty { return cached }
    return try await entryLoadMutex.withLock { [self] in
      while true {
        if let cached = archiveEntryCache.get(itemId: itemId), !cached.isEmpty { return cached }
        let generation = generationFor(itemId)
        let loaded = try await loadEntryNames()
        if generationFor(itemId) == generation {
          archiveEntryCache.put(itemId: itemId, entryNames: loaded)
          return loaded
        }
      }
    }
  }
  public func invalidate(itemId: String) {
    generationByItemId.withLock { $0[textKey(itemId)] = ($0[textKey(itemId)] ?? 0) &+ 1 }
    archiveEntryCache.invalidate(itemId: itemId)
  }
  private func generationFor(_ itemId: String) -> Int32 { generationByItemId.withLock { $0[textKey(itemId)] ?? 0 } }
}
