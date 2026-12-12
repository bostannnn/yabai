import CoreModel

// Swift errors need not be Equatable. Retain the identity of an error occurrence across data-class
// copies, rather than equating unrelated failures merely because their messages match.
final class RepositoryErrorReference: Hashable, Sendable {
  let error: any Error
  init(_ error: any Error) { self.error = error }
  private var identity: ObjectIdentifier {
    // Class errors retain Kotlin Throwable identity. Value errors receive an occurrence identity.
    type(of: error) is AnyClass ? ObjectIdentifier(error as AnyObject) : ObjectIdentifier(self)
  }
  static func == (lhs: RepositoryErrorReference, rhs: RepositoryErrorReference) -> Bool {
    lhs.identity == rhs.identity
  }
  func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}

public struct SourceProgressSyncFailure: Hashable, Sendable, ModelCopying {
  public var sourceType: SourceType
  private var errorReference: RepositoryErrorReference
  public var throwable: any Error {
    get { errorReference.error }
    set { errorReference = RepositoryErrorReference(newValue) }
  }
  public var artifact: RemoteSyncArtifact?
  public var blocksDependentArtifacts: Bool
  public init(
    sourceType: SourceType, throwable: any Error, artifact: RemoteSyncArtifact? = nil,
    blocksDependentArtifacts: Bool = false
  ) {
    self.sourceType = sourceType
    self.errorReference = RepositoryErrorReference(throwable)
    self.artifact = artifact
    self.blocksDependentArtifacts = blocksDependentArtifacts
  }
}

public struct SourceProgressSyncRegistry: Sendable {
  private let syncs: [any SourceProgressSync]
  public init(syncs: [any SourceProgressSync]) { self.syncs = syncs }
  public func syncFor(item: ReadableItem) -> (any SourceProgressSync)? {
    syncs.first { $0.supports(item: item) }
  }
  public func syncItem(item: ReadableItem) async throws -> Result<Void, any Error> {
    do {
      try await syncFor(item: item)?.syncItem(item: item)
      return .success(())
    } catch let error as CancellationError {
      throw error
    } catch { return .failure(error) }
  }
  public func pushPendingProgress(item: ReadableItem) async throws -> [SourceProgressSyncFailure] {
    try await pushPendingProgress(items: [item])
  }
  public func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure]
  {
    var failures: [SourceProgressSyncFailure] = []
    for sync in syncs {
      do {
        let result = try await sync.pushPendingProgress(items: items)
        try Task.checkCancellation()
        if result.contains(where: { isCancellation($0.throwable) }) { throw CancellationError() }
        failures += result
      } catch {
        if isCancellation(error) { throw CancellationError() }
        try Task.checkCancellation()
        failures.append(
          SourceProgressSyncFailure(
            sourceType: sync.sourceType, throwable: error, blocksDependentArtifacts: true))
      }
    }
    return failures
  }
}
