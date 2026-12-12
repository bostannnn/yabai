import CoreModel

public protocol SourceProgressSync: Sendable {
  var sourceType: SourceType { get }
  func supports(item: ReadableItem) -> Bool
  /// True when the pull has already succeeded without I/O (for example, no active session).
  /// The caller skips syncItem in that case.
  func completesSyncImmediately(item: ReadableItem) -> Bool
  func syncItem(item: ReadableItem) async throws
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure]
}

extension SourceProgressSync {
  public func completesSyncImmediately(item: ReadableItem) -> Bool { false }
  public func supports(item: ReadableItem) -> Bool { item.sourceType == sourceType }
}
