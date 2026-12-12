import CoreModel
import Synchronization

extension ReadableItem {
  public func remoteItemLocalStateSourceLibraryScopeId() -> String {
    "\(sourceType.rawValue):\(libraryId)"
  }
}

extension Array where Element == ReadableItem {
  public func remoteItemLocalStateSourceLibraryScopeIds() -> ModelStringSet {
    RemoteItemScopeIds.of(self).sourceLibraryScopeIds
  }

  public func remoteItemLocalStateScopeItemIds() -> ModelStringSet {
    RemoteItemScopeIds.of(self).itemIds
  }

  public func remoteItemLocalAvailabilityScopeIds() -> ModelStringSet {
    RemoteItemScopeIds.of(self).availabilityScopeIds
  }

  // Partial lists use these directly so they don't displace the cached full catalog.
  public func computeRemoteItemLocalStateScopeItemIds() -> ModelStringSet {
    ModelStringSet(lazy.filter { $0.sourceType != .LOCAL }.map(\.id))
  }

  public func computeRemoteItemLocalAvailabilityScopeIds(
    itemIds: ModelStringSet? = nil
  ) -> ModelStringSet {
    var result = itemIds ?? computeRemoteItemLocalStateScopeItemIds()
    for item in self {
      // seriesGroupKey already requires the grouping that seriesContainerId checks.
      if let key = item.seriesGroupKey(),
        let id = try? seriesContainerId(sourceType: item.sourceType, seriesKey: key)
      {
        result.insert(id)
      }
    }
    return result
  }
}

/// One shared entry by default. A task may supply its own cache for isolated observations.
final class RemoteItemScopeIds: Sendable {
  final class Cache: Sendable {
    fileprivate let last = Mutex<RemoteItemScopeIds?>(nil)
  }
  @TaskLocal static var cache = Cache()
  let items: [ReadableItem]
  private let scopes: Mutex<Scopes>

  private struct Scopes: Sendable {
    let items: [ReadableItem]
    private(set) var computationCount = 0

    lazy var itemIds: ModelStringSet = {
      computationCount += 1
      return items.computeRemoteItemLocalStateScopeItemIds()
    }()
    lazy var availabilityScopeIds: ModelStringSet = {
      computationCount += 1
      return items.computeRemoteItemLocalAvailabilityScopeIds(itemIds: itemIds)
    }()
    lazy var sourceLibraryScopeIds: ModelStringSet = {
      computationCount += 1
      return ModelStringSet(
        items.lazy.filter { $0.sourceType != .LOCAL }.map { $0.remoteItemLocalStateSourceLibraryScopeId() })
    }()
  }

  private init(items: [ReadableItem]) {
    self.items = items
    scopes = Mutex(Scopes(items: items))
  }

  static func of(_ items: [ReadableItem]) -> RemoteItemScopeIds {
    cache.last.withLock { cached in
      if let cached, cached.items == items { return cached }
      let entry = RemoteItemScopeIds(items: items)
      cached = entry
      return entry
    }
  }

  var itemIds: ModelStringSet { scopes.withLock { $0.itemIds } }
  var availabilityScopeIds: ModelStringSet { scopes.withLock { $0.availabilityScopeIds } }
  var sourceLibraryScopeIds: ModelStringSet { scopes.withLock { $0.sourceLibraryScopeIds } }
  var computationCount: Int { scopes.withLock { $0.computationCount } }
}
