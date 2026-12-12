import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import FeatureReaderComics
import Foundation

private struct RemoteCoverRequestKey: Hashable, Sendable {
  let itemId: [UInt16]
  let variant: LibraryCoverImageVariant
  let coverIdentity: [UInt16]?
}

private let remoteCoverCacheConcurrency = 4
private let noCoverIdentityPrefetchSegment = "no-cover-identity"

private func defaultOnlineCoverConnectivityPolicy() -> RemoteSourceConnectivityPolicy {
  let policy = RemoteSourceConnectivityPolicy()
  for source in SourceType.allCases where source != .LOCAL { policy.markReachable(source) }
  return policy
}

/// A live, read-only view of the controller's reset counter.
public struct CoverResetGeneration: AsyncSequence, Sendable {
  fileprivate let counter: CurrentValueFlow<Int64>
  public var value: Int64 { counter.value }
  public func makeAsyncIterator() -> ModelFlow<Int64>.AsyncIterator { counter.makeAsyncIterator() }
}

/// All request bookkeeping and publication share the visible registry's isolation.
/// Cache warm-up, fetches and deletion run on the data source's executor.
@MainActor public final class RemoteCoverController {
  private struct Request: Hashable, Sendable {
    let nonce: Int64
    let task: Task<Void, any Error>
  }
  private let coverDataSources: [SourceType: any RemoteCoverDataSource]
  private let coverAccess: [SourceType: any SourceCoverAccess]
  private let policy: RemoteSourceConnectivityPolicy
  private let registry: VisibleLibraryCoverRegistry
  private let applicationScope: TaskScope
  private let semaphore = ComicAsyncSemaphore(permits: remoteCoverCacheConcurrency)
  private var sourceTypeByItemId: ModelStringMap<SourceType> = [:]
  private var requests: ModelOrderedMap<RemoteCoverRequestKey, Request> = [:]
  private var sourceResetVersions: [SourceType: Int64] = [:]
  private var sourcesBeingReset = Set<SourceType>()
  private var warmedSources = Set<SourceType>()
  private var warmups: [SourceType: Request] = [:]
  private var lastErrorMessageBySource: [SourceType: String] = [:]
  private var nextRequestNonce: Int64 = 0
  private let resetCounter = CurrentValueFlow<Int64>(0)
  public var coverResetGeneration: CoverResetGeneration { .init(counter: resetCounter) }

  public init(
    coverDataSources: [SourceType: any RemoteCoverDataSource],
    coverAccess: [SourceType: any SourceCoverAccess],
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy? = nil,
    visibleLibraryCoverRegistry: VisibleLibraryCoverRegistry, applicationScope: TaskScope
  ) {
    self.coverDataSources = coverDataSources
    self.coverAccess = coverAccess
    policy = remoteSourceConnectivityPolicy ?? defaultOnlineCoverConnectivityPolicy()
    registry = visibleLibraryCoverRegistry
    self.applicationScope = applicationScope
  }

  public func coverImageUrlFor(item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    let source = item.sourceType
    if source == .LOCAL { return nonblank(item.coverUrl) }
    let asset = variant.toCoverAssetVariant()
    let identity = item.coverIdentityFileSegment()
    sourceTypeByItemId[item.id] = source
    let online = policy.canFetchCover(source)
    if online { scheduleCacheWarmup(source) }
    let visible = online
      ? registry.presentedUriFor(itemId: item.id, variant: asset, coverIdentity: identity)
      : registry.resolvedUriFor(itemId: item.id, variant: asset, coverIdentity: identity)
    if let visible { return visible }
    if !sourcesBeingReset.contains(source),
      let cached = nonblank(coverDataSources[source]?.cachedCover(item: item, variant: variant)?.uri.absoluteString)
    {
      registry.promoteResolvedUriImmediately(itemId: item.id, variant: asset, uri: cached, coverIdentity: identity)
      return registry.presentedUriFor(itemId: item.id, variant: asset, coverIdentity: identity)
    }
    guard coverDataSources[source]?.usesRemoteDisplayFallback != false, online,
      let url = coverAccess[source]?.remoteCoverUrl(item: item) else { return nil }
    let fallback = versionRemoteCoverUrl(source, url)
    registry.rememberDisplayedFallbackUri(itemId: item.id, variant: asset, uri: fallback, coverIdentity: identity)
    return fallback
  }

  public func coverPrefetchKeyFor(item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    guard item.sourceType != .LOCAL else { return nil }
    let identity = item.coverIdentityFileSegment() ?? noCoverIdentityPrefetchSegment
    return "remote-cover:\(rootLower(item.sourceType.rawValue)):\(item.id):\(rootLower(String(describing: variant)))"
      + ":cover=\(identity):coverv=\(sourceResetVersion(item.sourceType))"
  }

  public func ensureCoverCached(
    item: ReadableItem, variant: LibraryCoverImageVariant, scope: TaskScope,
    onError: @escaping @MainActor @Sendable (String) -> Void
  ) {
    let source = item.sourceType
    let identity = item.coverIdentityFileSegment()
    sourceTypeByItemId[item.id] = source
    let online = policy.canFetchCover(source)
    if online { scheduleCacheWarmup(source) }
    guard let dataSource = coverDataSources[source], !sourcesBeingReset.contains(source) else { return }
    if let cached = dataSource.cachedCover(item: item, variant: variant),
      let uri = nonblank(cached.uri.absoluteString)
    {
      registry.promoteResolvedUriWhenViewportIdle(
        itemId: item.id, variant: variant.toCoverAssetVariant(), uri: uri, coverIdentity: identity)
      lastErrorMessageBySource[source] = nil
      if cached.isPersistent && cached.matchesRequestedVariant { return }
    }
    let key = RemoteCoverRequestKey(itemId: textKey(item.id), variant: variant, coverIdentity: identity.map(textKey))
    guard online, requests[key] == nil else { return }
    let nonce = nextRequestNonce
    nextRequestNonce &+= 1
    let version = sourceResetVersion(source)
    let task = scope.launch { [self] in
      try await fetch(item, key, identity, dataSource, nonce, version, onError)
    }
    requests[key] = Request(nonce: nonce, task: task)
  }

  private func fetch(
    _ item: ReadableItem, _ key: RemoteCoverRequestKey, _ identity: String?,
    _ dataSource: any RemoteCoverDataSource, _ nonce: Int64, _ version: Int64,
    _ onError: @MainActor @Sendable (String) -> Void
  ) async throws {
    let source = item.sourceType
    func isActiveRequest() -> Bool {
      requests[key]?.nonce == nonce && sourceResetVersion(source) == version
        && sourceTypeByItemId[item.id] == source
    }
    defer { if requests[key]?.nonce == nonce { requests[key] = nil } }
    do {
      let uri = try await semaphore.withPermit {
        if let hit = dataSource.cachedCover(item: item, variant: key.variant),
          hit.isPersistent && hit.matchesRequestedVariant { return nonblank(hit.uri.absoluteString) }
        return try await dataSource.getCoverUri(item: item, variant: key.variant)?.absoluteString
      }
      try Task.checkCancellation()
      guard let uri = nonblank(uri), isActiveRequest() else { return }
      let asset = key.variant.toCoverAssetVariant()
      let current = registry.presentedUriFor(itemId: item.id, variant: asset, coverIdentity: identity)
      if current.map(textKey) != textKey(uri) {
        registry.promoteResolvedUriWhenViewportIdle(
          itemId: item.id, variant: asset, uri: uri, coverIdentity: identity)
      }
      lastErrorMessageBySource[source] = nil
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      try Task.checkCancellation()
      guard isActiveRequest() else { return }
      let message = "Unable to load \(source.coverSourceName) covers: \(error.userFacingMessage())"
      if lastErrorMessageBySource[source].map(textKey) != textKey(message) {
        lastErrorMessageBySource[source] = message
        onError(message)
      }
    }
  }

  public func prepareSource(sourceType: SourceType) {
    if policy.canFetchCover(sourceType) { scheduleCacheWarmup(sourceType) }
  }

  public func onLibraryViewportScrollingChanged(isScrolling: Bool) {
    registry.onViewportScrollingChanged(isScrolling: isScrolling)
  }

  public func resetSource(sourceType: SourceType) async throws {
    guard let reset = beginResetSource(sourceType: sourceType) else { return }
    try await reset()
  }

  // Hide old URIs before returning to the UI. The caller runs the remaining storage work once.
  func beginResetSource(sourceType: SourceType) -> (@MainActor @Sendable () async throws -> Void)? {
    guard let dataSource = coverDataSources[sourceType] else { return nil }
    sourcesBeingReset.insert(sourceType)
    warmedSources.remove(sourceType)
    warmups.removeValue(forKey: sourceType)?.task.cancel()
    bumpSourceResetVersion(sourceType)
    removeItems(forgetSource: false) { _, source in source == sourceType }
    return { [self] in
      defer {
        clearSource(sourceType: sourceType)
        bumpSourceResetVersion(sourceType)
        sourcesBeingReset.remove(sourceType)
      }
      try Task.checkCancellation()
      try await dataSource.clearCachedCovers()
    }
  }

  public func refreshSourceAfterCatalogSync(sourceType: SourceType) {
    bumpSourceResetVersion(sourceType)
    clearSource(sourceType: sourceType)
  }

  public func removeMissingItems(activeItemIds: ModelStringSet) {
    removeItems(forgetSource: true) { id, _ in !activeItemIds.contains(id) }
  }

  public func clearSource(sourceType: SourceType) {
    removeItems(forgetSource: true) { _, source in source == sourceType }
    lastErrorMessageBySource[sourceType] = nil
  }

  private func removeItems(forgetSource: Bool, matching: (String, SourceType) -> Bool) {
    var removed = Set<[UInt16]>()
    var keptSources = ModelStringMap<SourceType>()
    for (id, source) in sourceTypeByItemId {
      if matching(id, source) {
        removed.insert(textKey(id))
      } else if forgetSource {
        keptSources[id] = source
      }
    }
    guard !removed.isEmpty else { return }
    if forgetSource { sourceTypeByItemId = keptSources }
    var keptRequests = ModelOrderedMap<RemoteCoverRequestKey, Request>()
    var cancelled: [Request] = []
    for (key, request) in requests {
      if removed.contains(key.itemId) {
        cancelled.append(request)
      } else {
        keptRequests[key] = request
      }
    }
    requests = keptRequests
    registry.removeAll(where: removed.contains)
    // Cancellation handlers can run inline. Detach the old requests before invoking them.
    for request in cancelled { request.task.cancel() }
  }

  private func scheduleCacheWarmup(_ source: SourceType) {
    guard source != .LOCAL, !warmedSources.contains(source), warmups[source] == nil,
      let dataSource = coverDataSources[source] else { return }
    let nonce = nextRequestNonce
    nextRequestNonce &+= 1
    let task = applicationScope.launch { [self] in
      try await warm(source, dataSource, nonce)
    }
    warmups[source] = Request(nonce: nonce, task: task)
  }

  private func warm(_ source: SourceType, _ dataSource: any RemoteCoverDataSource, _ nonce: Int64) async throws {
    defer { if warmups[source]?.nonce == nonce { warmups[source] = nil } }
    try Task.checkCancellation()
    try await dataSource.warmCacheIndexes()
    try Task.checkCancellation()
    if warmups[source]?.nonce == nonce { warmedSources.insert(source) }
  }

  private func sourceResetVersion(_ source: SourceType) -> Int64 { sourceResetVersions[source] ?? 0 }

  private func bumpSourceResetVersion(_ source: SourceType) {
    sourceResetVersions[source] = sourceResetVersion(source) &+ 1
    resetCounter.update { $0 &+= 1 }
  }

  private func versionRemoteCoverUrl(_ source: SourceType, _ url: String) -> String {
    let version = sourceResetVersion(source)
    guard version > 0, nonblank(url) != nil, var uri = RemoteURI(url),
      let scheme = uri.scheme.map(rootLower), scheme == "http" || scheme == "https"
    else { return url }
    uri.fragment = [nonblank(uri.fragment), "coverv=\(version)"].compactMap { $0 }.joined(separator: "&")
    return uri.rendered() ?? url
  }
}
