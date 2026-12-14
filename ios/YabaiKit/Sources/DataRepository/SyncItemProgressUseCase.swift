import CoreModel

public struct SyncItemProgressUseCase: Sendable {
  private let sourceProgressSyncRegistry: SourceProgressSyncRegistry
  public init(sourceProgressSyncRegistry: SourceProgressSyncRegistry) {
    self.sourceProgressSyncRegistry = sourceProgressSyncRegistry
  }
  public func hasSyncFor(item: ReadableItem) -> Bool {
    sourceProgressSyncRegistry.syncFor(item: item) != nil
  }
  public func completesSyncImmediately(item: ReadableItem) -> Bool {
    sourceProgressSyncRegistry.syncFor(item: item)?.completesSyncImmediately(item: item) ?? true
  }
  public func callAsFunction(item: ReadableItem) async throws -> Result<Void, any Error> {
    try await sourceProgressSyncRegistry.syncItem(item: item)
  }
}
