import CoreModel
import DataRepository
import Testing

struct SourceProgressSyncRegistryTest {
  @Test("sync item rethrows cancellation")
  func syncItemRethrowsCancellation() async throws {
    let registry = SourceProgressSyncRegistry(syncs: [
      RecordingSourceSync(sourceType: .GRIMMORY, syncError: CancellationError())
    ])
    let item = ReadableItem(
      id: "grimmory:item:1", sourceType: .GRIMMORY, libraryId: "grimmory:library:1", remoteId: "1",
      title: "Book 1", format: .EPUB)
    await #expect(throws: CancellationError.self) { try await registry.syncItem(item: item) }
  }
  @Test("push pending progress rethrows cancellation")
  func pushPendingProgressRethrowsCancellation() async throws {
    let registry = SourceProgressSyncRegistry(syncs: [
      RecordingSourceSync(sourceType: .GRIMMORY, pushError: CancellationError())
    ])
    let item = ReadableItem(
      id: "grimmory:item:1", sourceType: .GRIMMORY, libraryId: "grimmory:library:1", remoteId: "1",
      title: "Book 1", format: .EPUB)
    await #expect(throws: CancellationError.self) {
      try await registry.pushPendingProgress(items: [item])
    }
  }
}
