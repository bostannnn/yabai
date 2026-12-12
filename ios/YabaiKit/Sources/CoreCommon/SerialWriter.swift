import Synchronization

/// One per owner. Register synchronously so scheduling cannot reorder successive submissions.
package final class SerialWriter: Sendable {
  private let tail = Mutex<Task<Void, any Error>?>(nil)

  package init() {}

  @discardableResult
  package func enqueue(
    on scope: TaskScope, _ write: @escaping @Sendable () async throws -> Void
  ) -> Task<Void, any Error> {
    tail.withLock { tail in
      let next = scope.launch { [previous = tail] in
        // Wait for completion even if the previous write failed or was cancelled.
        _ = await previous?.result
        try Task.checkCancellation()
        try await write()
      }
      tail = next
      return next
    }
  }
}
