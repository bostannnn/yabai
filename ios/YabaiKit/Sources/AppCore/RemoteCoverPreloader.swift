import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderComics

public struct RemoteCoverPreloadProgress: Hashable, Sendable {
  public let processedCount: Int
  public let totalCount: Int
  public let currentTitle: String?
  public let failedCount: Int

  public init(processedCount: Int, totalCount: Int, currentTitle: String?, failedCount: Int) {
    self.processedCount = processedCount
    self.totalCount = totalCount
    self.currentTitle = currentTitle
    self.failedCount = failedCount
  }

  public var fraction: Float { totalCount <= 0 ? 1 : Float(processedCount) / Float(totalCount) }
  public var label: String {
    var text = "\(processedCount) / \(totalCount) covers"
    if failedCount > 0 { text += ", \(failedCount) failed" }
    if let title = nonblank(currentTitle) { text += " - \(title)" }
    return text
  }

  public static func == (a: Self, b: Self) -> Bool {
    a.processedCount == b.processedCount && a.totalCount == b.totalCount
      && a.currentTitle.map(textKey) == b.currentTitle.map(textKey) && a.failedCount == b.failedCount
  }

  public func hash(into h: inout Hasher) {
    h.combine(processedCount)
    h.combine(totalCount)
    h.combine(currentTitle.map(textKey))
    h.combine(failedCount)
  }
}

public struct RemoteCoverPreloadResult: Hashable, Sendable {
  public let totalCount: Int
  public let succeededCount: Int
  public let failures: [RemoteCoverPreloadFailure]

  public init(totalCount: Int, succeededCount: Int, failures: [RemoteCoverPreloadFailure] = []) {
    self.totalCount = totalCount
    self.succeededCount = succeededCount
    self.failures = failures
  }

  public var failedCount: Int { failures.count }
  public var message: String {
    failedCount == 0 ? "Preloaded \(succeededCount) covers."
      : "Preloaded \(succeededCount) of \(totalCount) covers; \(failedCount) failed."
  }
}

public struct RemoteCoverPreloadFailure: Hashable, Sendable {
  public let item: ReadableItem
  public let variant: LibraryCoverImageVariant
  public let reason: String

  public init(item: ReadableItem, variant: LibraryCoverImageVariant, reason: String) {
    self.item = item
    self.variant = variant
    self.reason = reason
  }

  public static func == (a: Self, b: Self) -> Bool {
    a.item == b.item && a.variant == b.variant && textEquals(a.reason, b.reason)
  }

  public func hash(into h: inout Hasher) {
    h.combine(item)
    h.combine(variant)
    h.combine(textKey(reason))
  }
}

public struct RemoteCoverPreloadTarget: Hashable, Sendable {
  public let item: ReadableItem
  public let variant: LibraryCoverImageVariant

  public init(item: ReadableItem, variant: LibraryCoverImageVariant) {
    self.item = item
    self.variant = variant
  }

  fileprivate func failure(_ reason: String) -> RemoteCoverPreloadFailure {
    RemoteCoverPreloadFailure(item: item, variant: variant, reason: reason)
  }
}

private let remoteCoverPreloadConcurrency = 4

public final class RemoteCoverPreloader: Sendable {
  @usableFromInline static let defaultVariants: [LibraryCoverImageVariant] =
    [.ShelfPreview, .Grid, .GridLarge, .GridExtraLarge, .Detailed]

  enum Preparation: Sendable {
    case finished(RemoteCoverPreloadProgress, RemoteCoverPreloadResult)
    case cacheOnly(any RemoteCoverDataSource, [RemoteCoverPreloadTarget], RemoteCoverPreloadProgress)
    case ready(any RemoteCoverDataSource, [RemoteCoverPreloadTarget], RemoteCoverPreloadProgress)
  }

  private let coverDataSources: [SourceType: any RemoteCoverDataSource]
  private let policy: RemoteSourceConnectivityPolicy

  public init(
    coverDataSources: [SourceType: any RemoteCoverDataSource],
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    self.coverDataSources = coverDataSources
    policy = remoteSourceConnectivityPolicy
  }

  public func preload(
    sourceType: SourceType, items: [ReadableItem],
    variants: [LibraryCoverImageVariant] = RemoteCoverPreloader.defaultVariants,
    onProgress: @Sendable (RemoteCoverPreloadProgress) async -> Void
  ) async throws -> RemoteCoverPreloadResult {
    let targets = buildTargets(sourceType: sourceType, items: items, variants: variants)
    return try await preloadTargets(sourceType: sourceType, targets: targets, onProgress: onProgress)
  }

  func buildTargets(
    sourceType: SourceType, items: [ReadableItem], variants: [LibraryCoverImageVariant] = defaultVariants
  ) -> [RemoteCoverPreloadTarget] {
    let unique = distinctBy(variants) { $0.toCoverAssetVariant() }
    return items.filter { $0.sourceType == sourceType && sourceType != .LOCAL }.flatMap { item in
      unique.map { RemoteCoverPreloadTarget(item: item, variant: $0) }
    }
  }

  func prepare(sourceType: SourceType, targets: [RemoteCoverPreloadTarget]) -> Preparation {
    let initial = RemoteCoverPreloadProgress(
      processedCount: 0, totalCount: targets.count, currentTitle: nil, failedCount: 0)
    guard let source = coverDataSources[sourceType], !targets.isEmpty else {
      let failures = targets.map { $0.failure("Cover source unavailable.") }
      return .finished(initial, RemoteCoverPreloadResult(
        totalCount: targets.count, succeededCount: 0, failures: failures))
    }
    guard policy.canFetchCover(sourceType) else { return .cacheOnly(source, targets, initial) }
    return .ready(source, targets, initial)
  }

  public func preloadTargets(
    sourceType: SourceType, targets: [RemoteCoverPreloadTarget],
    onProgress: @Sendable (RemoteCoverPreloadProgress) async -> Void
  ) async throws -> RemoteCoverPreloadResult {
    try await run(prepare(sourceType: sourceType, targets: targets), onProgress: onProgress)
  }

  func run(
    _ preparation: Preparation, onProgress: @Sendable (RemoteCoverPreloadProgress) async -> Void
  ) async throws -> RemoteCoverPreloadResult {
    try Task.checkCancellation()
    switch preparation {
    case let .finished(initial, result):
      await onProgress(initial)
      try Task.checkCancellation()
      return result
    case let .cacheOnly(source, targets, initial):
      await onProgress(initial)
      var failures: [RemoteCoverPreloadFailure] = []
      for target in targets {
        try Task.checkCancellation()
        if let cached = await source.validatedCover(item: target.item, variant: target.variant),
          cached.isPersistent && cached.matchesRequestedVariant { continue }
        failures.append(target.failure("Cover source unavailable."))
      }
      try Task.checkCancellation()
      return RemoteCoverPreloadResult(
        totalCount: targets.count, succeededCount: targets.count - failures.count, failures: failures)
    case let .ready(source, targets, initial):
      return try await fetch(source, targets, initial, onProgress)
    }
  }

  private func fetch(
    _ source: any RemoteCoverDataSource, _ targets: [RemoteCoverPreloadTarget],
    _ initial: RemoteCoverPreloadProgress, _ onProgress: @Sendable (RemoteCoverPreloadProgress) async -> Void
  ) async throws -> RemoteCoverPreloadResult {
    try await source.warmCacheIndexes()
    try Task.checkCancellation()
    await onProgress(initial)
    let semaphore = ComicAsyncSemaphore(permits: remoteCoverPreloadConcurrency)
    var processed = 0
    var failures: [RemoteCoverPreloadFailure] = []
    // The parent serializes progress and collects failures in completion order.
    try await withThrowingTaskGroup(of: (String, RemoteCoverPreloadFailure?).self) { group in
      for target in targets {
        group.addTask {
          let failure = try await semaphore.withPermit {
            try await Self.preloadTarget(source, target)
          }
          return (target.item.title, failure)
        }
      }
      for try await (title, failure) in group {
        try Task.checkCancellation()
        processed += 1
        if let failure { failures.append(failure) }
        await onProgress(RemoteCoverPreloadProgress(
          processedCount: processed, totalCount: targets.count, currentTitle: title, failedCount: failures.count))
      }
    }
    try Task.checkCancellation()
    return RemoteCoverPreloadResult(
      totalCount: targets.count, succeededCount: processed - failures.count, failures: failures)
  }

  private static func preloadTarget(_ source: any RemoteCoverDataSource, _ target: RemoteCoverPreloadTarget)
    async throws -> RemoteCoverPreloadFailure?
  {
    if let cached = source.cachedCover(item: target.item, variant: target.variant),
      cached.isPersistent && cached.matchesRequestedVariant { return nil }
    do {
      let url = try await source.getCoverUri(item: target.item, variant: target.variant)
      try Task.checkCancellation()
      return url == nil ? target.failure("No cover URI was returned.") : nil
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      try Task.checkCancellation()
      return target.failure(error.userFacingMessage())
    }
  }
}
