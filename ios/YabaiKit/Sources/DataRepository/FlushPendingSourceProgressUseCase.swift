import CoreModel

public struct FlushPendingSourceProgressUseCase: Sendable {
  private let sourceProgressSyncRegistry: SourceProgressSyncRegistry
  public init(sourceProgressSyncRegistry: SourceProgressSyncRegistry) {
    self.sourceProgressSyncRegistry = sourceProgressSyncRegistry
  }
  public func callAsFunction(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] {
    try await sourceProgressSyncRegistry.pushPendingProgress(items: items)
  }
}
