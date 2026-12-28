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

  init(_ item: ReadableItem, _ variant: LibraryCoverImageVariant, _ identity: String?) {
    itemId = textKey(item.id)
    self.variant = variant
    coverIdentity = identity.map(textKey)
  }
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
    var cacheOnly = false
  }
  private let coverDataSources: [SourceType: any RemoteCoverDataSource]
  private let coverAccess: [SourceType: any SourceCoverAccess]
  private let lookup: (@Sendable (String) async throws -> ReadableItem?)?
  private let policy: RemoteSourceConnectivityPolicy
  private let connectivity: RemoteSourceConnectivityStartupCoordinator?
  private let registry: VisibleLibraryCoverRegistry
  private let applicationScope: TaskScope
  private let semaphore = ComicAsyncSemaphore(permits: remoteCoverCacheConcurrency)
  private var sourceTypeByItemId: ModelStringMap<SourceType> = [:]
  private var requests: ModelOrderedMap<RemoteCoverRequestKey, Request> = [:]
  private var retries: [RemoteCoverRequestKey: RemoteCoverRetry] = [:]
  var retryPolicy = RemoteCoverRetryPolicy()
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
    connectivity: RemoteSourceConnectivityStartupCoordinator? = nil,
    visibleLibraryCoverRegistry: VisibleLibraryCoverRegistry, applicationScope: TaskScope,
    lookup: (@Sendable (String) async throws -> ReadableItem?)? = nil
  ) {
    self.lookup = lookup
    self.coverDataSources = coverDataSources
    self.coverAccess = coverAccess
    policy = remoteSourceConnectivityPolicy ?? defaultOnlineCoverConnectivityPolicy()
    self.connectivity = connectivity
    registry = visibleLibraryCoverRegistry
    self.applicationScope = applicationScope
  }

  // List entries retain a URL but omit the file key and remote ID. Keep their pending
  // lookups separate so a late miss cannot clear a hydrated item's successful lookup.
  private func displayIdentity(_ item: ReadableItem) -> String? {
    let identity = item.coverIdentityFileSegment()
    if lookup != nil && item.remoteId == nil { return "snapshot:" + (identity ?? "") }
    return identity
  }

  public func coverImageUrlFor(item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    let source = item.sourceType
    if source == .LOCAL { return nonblank(item.coverUrl) }
    let asset = variant.toCoverAssetVariant()
    let identity = displayIdentity(item)
    sourceTypeByItemId[item.id] = source
    let online = policy.canFetchCover(source)
    scheduleCacheWarmup(source)
    let visible = online
      ? registry.presentedUriFor(itemId: item.id, variant: asset, coverIdentity: identity)
      : registry.resolvedUriFor(itemId: item.id, variant: asset, coverIdentity: identity)
    if let visible { return visible }
    if !sourcesBeingReset.contains(source), let dataSource = coverDataSources[source],
      !registry.hasPendingUri(itemId: item.id, variant: asset, coverIdentity: identity)
    {
      // Display alone can discover a cold file (including offline), never start a download.
      if registry.beginDisplayLookup(itemId: item.id, variant: asset, coverIdentity: identity) {
        requestCover(item, variant, identity, dataSource, scope: applicationScope, onError: nil)
      }
      if (item.remoteId != nil || lookup == nil),
        let cached = nonblank(dataSource.indexedCoverURL(item: item, variant: variant)?.absoluteString) {
        registry.promoteResolvedUriImmediately(itemId: item.id, variant: asset, uri: cached, coverIdentity: identity)
        return cached
      }
    }
    guard coverDataSources[source]?.usesRemoteDisplayFallback != false, online,
      let url = coverAccess[source]?.remoteCoverUrl(item: item) else { return nil }
    let fallback = versionRemoteCoverUrl(source, url)
    registry.rememberDisplayedFallbackUri(itemId: item.id, variant: asset, uri: fallback, coverIdentity: identity)
    return fallback
  }

  public func coverPrefetchKeyFor(item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    guard item.sourceType != .LOCAL else { return nil }
    let identity = displayIdentity(item)
    let base = "remote-cover:\(rootLower(item.sourceType.rawValue)):\(item.id):\(rootLower(String(describing: variant)))"
      + ":cover=\(identity ?? noCoverIdentityPrefetchSegment):coverv=\(sourceResetVersion(item.sourceType))"
    // A local-only pass must not consume the next online signal.
    guard policy.canFetchCover(item.sourceType) else { return base + ":offline" }
    guard !retries.isEmpty, let retry = retries[RemoteCoverRequestKey(item, variant, identity)] else { return base }
    return retryPolicy.now() < retry.eligibleAt ? nil : base + ":retry=\(retry.nonce)"
  }

  public func ensureCoverCached(
    item: ReadableItem, variant: LibraryCoverImageVariant, scope: TaskScope,
    onError: @escaping @MainActor @Sendable (String) -> Void
  ) {
    let source = item.sourceType
    let identity = displayIdentity(item)
    sourceTypeByItemId[item.id] = source
    let online = policy.canFetchCover(source)
    scheduleCacheWarmup(source)
    guard let dataSource = coverDataSources[source], !sourcesBeingReset.contains(source) else { return }
    if !online {
      // Connectivity can drop during the stagger after the grid saved an online key.
      // Keep any existing cooldown while invalidating that key for the next online pass.
      let key = RemoteCoverRequestKey(item, variant, identity)
      retries[key] = RemoteCoverRetry(nonce: nextRequestNonce, eligibleAt: retries[key]?.eligibleAt ?? retryPolicy.now())
      nextRequestNonce &+= 1
    }
    requestCover(item, variant, identity, dataSource, scope: scope, onError: online ? onError : nil)
  }

  private func requestCover(
    _ item: ReadableItem, _ variant: LibraryCoverImageVariant, _ identity: String?,
    _ dataSource: any RemoteCoverDataSource, scope: TaskScope,
    onError: (@MainActor @Sendable (String) -> Void)?
  ) {
    let key = RemoteCoverRequestKey(item, variant, identity)
    if onError != nil, let retry = retries[key], retryPolicy.now() < retry.eligibleAt { return }
    let source = item.sourceType
    if let previous = requests[key] {
      // Only a visible online prefetch can upgrade a pending local lookup.
      guard previous.cacheOnly, onError != nil else { return }
      previous.task.cancel()
    }
    let nonce = nextRequestNonce
    nextRequestNonce &+= 1
    let version = sourceResetVersion(source)
    let task = scope.launch { [self] in
      try await fetch(item, key, identity, dataSource, nonce, version, onError)
    }
    requests[key] = Request(nonce: nonce, task: task, cacheOnly: onError == nil)
  }

  private func fetch(
    _ item: ReadableItem, _ key: RemoteCoverRequestKey, _ identity: String?,
    _ dataSource: any RemoteCoverDataSource, _ nonce: Int64, _ version: Int64,
    _ onError: (@MainActor @Sendable (String) -> Void)?
  ) async throws {
    let source = item.sourceType
    func isActiveRequest() -> Bool {
      requests[key]?.nonce == nonce && sourceResetVersion(source) == version
        && sourceTypeByItemId[item.id] == source
    }
    func rearm(after delay: Duration = .seconds(30)) {
      retries[key] = RemoteCoverRetry(nonce: nonce, eligibleAt: retryPolicy.now() + delay)
    }
    defer { if requests[key]?.nonce == nonce { requests[key] = nil } }
    do {
      let snapshot = item.remoteId == nil && lookup != nil
      let resolved: ReadableItem
      if snapshot, let lookup {
        let row = try await semaphore.withPermit { try await lookup(item.id) }
        try Task.checkCancellation()
        guard isActiveRequest() else { return }
        // A removed book can still have an old local file. Never fetch using partial metadata.
        if let row, row.sourceType == source, textEquals(row.id, item.id) {
          resolved = row
        } else {
          resolved = item
        }
      } else {
        resolved = item
      }
      let cached = try await semaphore.withPermit {
        await dataSource.validatedCover(item: resolved, variant: key.variant)
      }
      try Task.checkCancellation()
      guard isActiveRequest() else { return }
      let asset = key.variant.toCoverAssetVariant()
      if let cached, let url = nonblank(cached.uri.absoluteString) {
        registry.promoteResolvedUriWhenViewportIdle(
          itemId: item.id, variant: asset, uri: url, coverIdentity: identity)
        lastErrorMessageBySource[source] = nil
        if cached.isPersistent && cached.matchesRequestedVariant { return }
      } else {
        registry.discardMissingFile(itemId: item.id, variant: asset, coverIdentity: identity)
      }
      if !policy.canFetchCover(source), let connectivity {
        // Its answer changes the prefetch key, and the screen asks for this cover again.
        applicationScope.launch { try await connectivity.checkForScreen(source) }
      }
      guard onError != nil, !snapshot || resolved.remoteId != nil else { return }
      let uri = try await retryPolicy.load {
        guard isActiveRequest() else { throw CancellationError() }
        return try await semaphore.withPermit { [policy] in
          guard policy.canFetchCover(source) else { throw CancellationError() }
          return try await dataSource.getCoverUri(item: resolved, variant: key.variant)?.absoluteString
        }
      }
      try Task.checkCancellation()
      guard isActiveRequest() else { return }
      guard let uri = nonblank(uri) else { rearm(); return }
      registry.promoteResolvedUriWhenViewportIdle(
        itemId: item.id, variant: asset, uri: uri, coverIdentity: identity)
      lastErrorMessageBySource[source] = nil
    } catch {
      try Task.checkCancellation()
      guard isActiveRequest(), let onError else { throw error }
      if isCancellation(error) {
        rearm(after: .zero)
        throw CancellationError()
      }
      rearm()
      let message = "Unable to load \(source.coverSourceName) covers: \(error.userFacingMessage())"
      if lastErrorMessageBySource[source].map(textKey) != textKey(message) {
        lastErrorMessageBySource[source] = message
        onError(message)
      }
    }
  }

  public func prepareSource(sourceType: SourceType) {
    scheduleCacheWarmup(sourceType)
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

  public func refreshSourceAfterCatalogSync(sourceType: SourceType, catalogTracksCoverChanges: Bool = false) {
    lastErrorMessageBySource[sourceType] = nil
    if catalogTracksCoverChanges {
      // The catalog drops removed IDs. New IDs and revised covers already change the
      // grid's prefetch key. Changing the source version would invalidate every key.
      rearmMissingCovers(sourceType)
      return
    }
    bumpSourceResetVersion(sourceType)
    // The files are named after the cover's identity, so a sync can't have changed the ones that are already here.
    removeItems(forgetSource: false, keepingSaved: true) { _, source in source == sourceType }
  }

  private func rearmMissingCovers(_ source: SourceType) {
    guard policy.canFetchCover(source), !retries.isEmpty else { return }
    var changed = false
    for key in retries.keys {
      let id = String(decoding: key.itemId, as: UTF16.self)
      guard sourceTypeByItemId[id] == source, requests[key]?.cacheOnly != false else { continue }
      // A successful retry keeps its nonce. Don't rearm a saved or still scrolling cover.
      let identity = key.coverIdentity.map { String(decoding: $0, as: UTF16.self) }
      let variant = key.variant.toCoverAssetVariant()
      guard registry.resolvedUriFor(itemId: id, variant: variant, coverIdentity: identity) == nil,
        !registry.hasPendingUri(itemId: id, variant: variant, coverIdentity: identity)
      else { continue }
      retries[key] = RemoteCoverRetry(nonce: nextRequestNonce, eligibleAt: retryPolicy.now())
      nextRequestNonce &+= 1
      changed = true
    }
    if changed { resetCounter.update { $0 &+= 1 } }
  }

  public func removeMissingItems(activeItemIds: ModelStringSet) {
    removeItems(forgetSource: true) { id, _ in !activeItemIds.contains(id) }
  }

  public func clearSource(sourceType: SourceType) {
    removeItems(forgetSource: true) { _, source in source == sourceType }
    lastErrorMessageBySource[sourceType] = nil
  }

  private func removeItems(
    forgetSource: Bool, keepingSaved: Bool = false, matching: (String, SourceType) -> Bool
  ) {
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
    if !retries.isEmpty { retries = retries.filter { !removed.contains($0.key.itemId) } }
    registry.removeAll(keepingSaved: keepingSaved, where: removed.contains)
    // Cancellation handlers can run inline. Detach the old requests before invoking them.
    for request in cancelled { request.task.cancel() }
  }

  private func scheduleCacheWarmup(_ source: SourceType) {
    guard source != .LOCAL, !sourcesBeingReset.contains(source), !warmedSources.contains(source), warmups[source] == nil,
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
