import CoreModel

public enum RemoteSyncArtifact: String, CaseIterable, Hashable, Sendable {
  case PROGRESS, JOURNAL_ENTRY, READING_SESSION
}

public struct RemoteSyncCapability: Hashable, Sendable, ModelCopying {
  public var sourceType: SourceType
  public var supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact>
  public init(sourceType: SourceType, supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact>) {
    self.sourceType = sourceType
    self.supportedArtifacts = supportedArtifacts
  }
  public func supports(artifact: RemoteSyncArtifact) -> Bool {
    supportedArtifacts.contains(artifact)
  }
}

public struct RemoteArtifactFlushRequest: Hashable, Sendable, ModelCopying {
  public var items: [ReadableItem]
  public var artifacts: ModelOrderedSet<RemoteSyncArtifact>
  public init(
    items: [ReadableItem],
    artifacts: ModelOrderedSet<RemoteSyncArtifact> = ModelOrderedSet(RemoteSyncArtifact.allCases)
  ) {
    self.items = items
    self.artifacts = artifacts
  }
}

public protocol SourceRemoteArtifactSupport: Sendable {
  var sourceType: SourceType { get }
  var supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact> { get }
}

public struct FlushPendingRemoteArtifactsUseCase: Sendable {
  private let flushPendingSourceProgressUseCase: FlushPendingSourceProgressUseCase
  private let remoteJournalPusher: any RemoteJournalPusher
  private let sourceJournalPushers: [any SourceRemoteJournalPusher]
  public init(
    flushPendingSourceProgressUseCase: FlushPendingSourceProgressUseCase,
    remoteJournalPusher: any RemoteJournalPusher,
    sourceJournalPushers: [any SourceRemoteJournalPusher]
  ) {
    self.flushPendingSourceProgressUseCase = flushPendingSourceProgressUseCase
    self.remoteJournalPusher = remoteJournalPusher
    self.sourceJournalPushers = sourceJournalPushers
  }
  public func callAsFunction(request: RemoteArtifactFlushRequest) async throws
    -> [SourceProgressSyncFailure]
  {
    let remoteItems = request.items.filter { $0.sourceType != .LOCAL }
    if remoteItems.isEmpty || request.artifacts.isEmpty { return [] }
    var failures: [SourceProgressSyncFailure] = []
    var itemsBySource = ModelOrderedMap<SourceType, [ReadableItem]>()
    for item in remoteItems { itemsBySource[item.sourceType, default: []].append(item) }
    let capabilitiesBySource = sourceCapabilitiesBySource()
    if request.artifacts.contains(.PROGRESS) {
      failures += try await flushPendingSourceProgressUseCase(items: remoteItems).map { failure in
        failure.copy { $0.artifact = $0.artifact ?? .PROGRESS }
      }
    }
    let failedProgressSources = Set(
      failures.filter {
        $0.artifact == .PROGRESS && $0.blocksDependentArtifacts
      }.map(\.sourceType))
    let journalArtifacts = request.artifacts.filter {
      $0 == .JOURNAL_ENTRY || $0 == .READING_SESSION
    }
    if journalArtifacts.isEmpty { return failures }
    for (sourceType, sourceItems) in itemsBySource where !failedProgressSources.contains(sourceType)
    {
      let supported = ModelOrderedSet(
        journalArtifacts.filter {
          capabilitiesBySource[sourceType]?.supports(artifact: $0) == true
        })
      if supported.isEmpty { continue }
      let pusherFailures: [any Error]
      do {
        pusherFailures = try await remoteJournalPusher.pushPendingJournalEntries(
          sourceType: sourceType, items: sourceItems, artifacts: supported)
      } catch {
        if isCancellation(error) { throw CancellationError() }
        try Task.checkCancellation()
        pusherFailures = [error]
      }
      try Task.checkCancellation()
      if pusherFailures.contains(where: isCancellation) { throw CancellationError() }
      failures += pusherFailures.map {
        SourceProgressSyncFailure(
          sourceType: sourceType, throwable: $0,
          artifact: supported.count == 1 ? supported.first : nil)
      }
    }
    return failures
  }
  private func sourceCapabilitiesBySource() -> ModelOrderedMap<SourceType, RemoteSyncCapability> {
    var capabilities = ModelOrderedMap<SourceType, ModelOrderedSet<RemoteSyncArtifact>>()
    for support in sourceJournalPushers {
      capabilities[support.sourceType] = capabilities[support.sourceType, default: []].union(
        support.supportedArtifacts)
    }
    return ModelOrderedMap(
      capabilities.map { source, artifacts in
        (source, RemoteSyncCapability(sourceType: source, supportedArtifacts: artifacts))
      })
  }
}
