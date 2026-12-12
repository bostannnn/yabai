import CoreCommon
import CoreModel
import Foundation
import Synchronization

public protocol RemoteItemLocalStateCache: Sendable {
  func load(items: [ReadableItem]) -> RemoteItemLocalState?
  func store(items: [ReadableItem], state: RemoteItemLocalState)
}

public struct EmptyRemoteItemLocalStateCache: RemoteItemLocalStateCache {
  public init() {}
  public func load(items: [ReadableItem]) -> RemoteItemLocalState? { nil }
  public func store(items: [ReadableItem], state: RemoteItemLocalState) {}
}

struct RemoteItemLocalStateCacheScope: Sendable, Hashable {
  let sourceLibraryScopeId: String
  let itemIds: ModelStringSet
  let availabilityScopeIds: ModelStringSet
  var key: String { sourceLibraryScopeId.sha256Hex() }
  var preferenceKey: String { "scope:" + key }
  static func == (a: Self, b: Self) -> Bool {
    textEquals(a.sourceLibraryScopeId, b.sourceLibraryScopeId) && a.itemIds == b.itemIds
      && a.availabilityScopeIds == b.availabilityScopeIds
  }
  func hash(into h: inout Hasher) {
    h.combine(textKey(sourceLibraryScopeId))
    h.combine(itemIds)
    h.combine(availabilityScopeIds)
  }
}

extension Array where Element == ReadableItem {
  func remoteItemLocalStateCacheScopes() -> [RemoteItemLocalStateCacheScope] {
    let groups = Dictionary(grouping: lazy.filter { $0.sourceType != .LOCAL }) {
      textKey($0.remoteItemLocalStateSourceLibraryScopeId())
    }
    return groups.sorted { $0.key.lexicographicallyPrecedes($1.key) }.map { key, items in
      let id = String(decoding: key, as: UTF16.self)
      let ids = items.computeRemoteItemLocalStateScopeItemIds()
      return RemoteItemLocalStateCacheScope(
        sourceLibraryScopeId: id, itemIds: ids,
        availabilityScopeIds: items.computeRemoteItemLocalAvailabilityScopeIds(itemIds: ids))
    }
  }
}

extension RemoteItemLocalState {
  fileprivate func scopedTo(_ scope: RemoteItemLocalStateCacheScope) -> Self {
    Self(
      downloadedItemIds: ModelStringSet(downloadedItemIds.filter(scope.itemIds.contains)),
      locallyAvailableItemIds: ModelStringSet(
        locallyAvailableItemIds.filter(scope.availabilityScopeIds.contains)),
      knownSourceLibraryScopeIds: [scope.sourceLibraryScopeId])
  }
}

extension Array where Element == RemoteItemLocalState {
  fileprivate func mergeOrNull() -> RemoteItemLocalState? {
    guard !isEmpty else { return nil }
    return RemoteItemLocalState(
      downloadedItemIds: ModelStringSet(flatMap(\.downloadedItemIds)),
      locallyAvailableItemIds: ModelStringSet(flatMap(\.locallyAvailableItemIds)),
      knownSourceLibraryScopeIds: ModelStringSet(flatMap(\.knownSourceLibraryScopeIds)))
  }
}

private struct RemoteItemLocalStateCacheEntry: Hashable, Sendable {
  let scope: RemoteItemLocalStateCacheScope
  let state: RemoteItemLocalState

  func matching(_ current: RemoteItemLocalStateCacheScope) -> RemoteItemLocalState? {
    textEquals(scope.sourceLibraryScopeId, current.sourceLibraryScopeId)
      ? state.scopedTo(current) : nil
  }

  // Keep the v2 fields even though only the library and available IDs are persisted.
  func encoded() -> String? {
    let object: [String: Any] = [
      "version": 2, "sourceLibraryScopeId": scope.sourceLibraryScopeId,
      "itemIds": [], "availabilityScopeIds": [],
      "downloadedItemIds": state.downloadedItemIds.sorted(by: textLess),
      "locallyAvailableItemIds": state.locallyAvailableItemIds.sorted(by: textLess),
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
    return String(decoding: data, as: UTF8.self)
  }

  static func decode(_ value: String) -> Self? {
    guard let object = try? JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any],
      let items = object["itemIds"] as? [String],
      let available = object["availabilityScopeIds"] as? [String],
      let downloaded = object["downloadedItemIds"] as? [String],
      let local = object["locallyAvailableItemIds"] as? [String]
    else { return nil }
    let id: String
    switch object["version"] as? Int {
    case 1:
      guard let ids = object["sourceLibraryScopeIds"] as? [String], distinctText(ids).count == 1,
        let first = ids.first
      else { return nil }
      id = first
    case 2:
      guard let single = object["sourceLibraryScopeId"] as? String else { return nil }
      id = single
    default: return nil
    }
    return Self(
      scope: .init(
        sourceLibraryScopeId: id, itemIds: ModelStringSet(items),
        availabilityScopeIds: ModelStringSet(available)),
      state: .init(
        downloadedItemIds: ModelStringSet(downloaded),
        locallyAvailableItemIds: ModelStringSet(local), knownSourceLibraryScopeIds: [id]))
  }
}

public final class InMemoryRemoteItemLocalStateCache: RemoteItemLocalStateCache {
  private let entries = Mutex(ModelStringMap<RemoteItemLocalStateCacheEntry>())
  public init() {}
  public func load(items: [ReadableItem]) -> RemoteItemLocalState? {
    let scopes = items.remoteItemLocalStateCacheScopes()
    return entries.withLock { cache in
      scopes.compactMap { cache[$0.key]?.matching($0) }.mergeOrNull()
    }
  }
  public func store(items: [ReadableItem], state: RemoteItemLocalState) {
    let scopes = items.remoteItemLocalStateCacheScopes()
    entries.withLock { cache in
      for scope in scopes { cache[scope.key] = .init(scope: scope, state: state.scopedTo(scope)) }
    }
  }
}

public final class SharedPreferencesRemoteItemLocalStateCache: RemoteItemLocalStateCache {
  private let preferences: any StartupPreferences
  private let lastStored = Mutex(ModelStringMap<RemoteItemLocalState>())
  public init(
    preferences: any StartupPreferences = UserDefaultsStartupPreferences(
      suiteName: "remote_item_local_state_cache")
  ) {
    self.preferences = preferences
  }
  public func load(items: [ReadableItem]) -> RemoteItemLocalState? {
    let scopes = items.remoteItemLocalStateCacheScopes()
    return lastStored.withLock { cache in
      scopes.compactMap { scope -> RemoteItemLocalState? in
        let key = scope.preferenceKey
        guard let value = preferences.getString(key),
          let state = RemoteItemLocalStateCacheEntry.decode(value)?.matching(scope)
        else { return nil }
        cache[key] = state
        return state
      }.mergeOrNull()
    }
  }
  public func store(items: [ReadableItem], state: RemoteItemLocalState) {
    let scopes = items.remoteItemLocalStateCacheScopes()
    lastStored.withLock { cache in
      var edit = StartupPreferencesEdit()
      for scope in scopes {
        let key = scope.preferenceKey
        let scoped = state.scopedTo(scope)
        guard cache[key] != scoped,
          let encoded = RemoteItemLocalStateCacheEntry(scope: scope, state: scoped).encoded()
        else { continue }
        edit.changes.append(.putString(key: key, value: encoded))
        cache[key] = scoped
      }
      if !edit.changes.isEmpty { preferences.apply(edit) }
    }
  }
}
