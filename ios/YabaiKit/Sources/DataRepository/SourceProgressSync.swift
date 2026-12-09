import CoreModel

public protocol SourceProgressSync: Sendable {
  var sourceType: SourceType { get }
  func supports(item: ReadableItem) -> Bool
  func syncItem(item: ReadableItem) async throws
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure]
}

extension SourceProgressSync {
  public func supports(item: ReadableItem) -> Bool { item.sourceType == sourceType }
}
