import CoreModel

func mapListsFlow<S: AsyncSequence & Sendable, R: Sendable>(
  _ source: S, _ transform: @escaping @Sendable (S.Element) throws -> R
) -> ModelFlow<R> where S.Element: Sendable {
  ModelFlow {
    AsyncThrowingStream { continuation in
      let task = Task { @concurrent in
        do {
          for try await value in source {
            try Task.checkCancellation()
            continuation.yield(try transform(value))
          }
          continuation.finish()
        } catch { continuation.finish(throwing: error) }
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }
}
func combineListsFlows<T: Sendable>(_ sources: [ModelFlow<T>]) -> ModelFlow<[T]> {
  ModelFlow {
    AsyncThrowingStream { output in
      let task = Task { @concurrent in
        do {
          // A single consumer orders all updates and publishes outside application locks.
          let updates = AsyncThrowingStream<(Int, T), any Error>.makeStream()
          try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
              do {
                try await withThrowingTaskGroup(of: Void.self) { upstream in
                  for (index, source) in sources.enumerated() {
                    upstream.addTask {
                      for try await value in source {
                        try Task.checkCancellation()
                        updates.continuation.yield((index, value))
                      }
                    }
                  }
                  do {
                    while try await upstream.next() != nil {}
                  } catch {
                    // Finish before the group drains: an upstream may be slow to cancel.
                    // Finishing output also cancels the parent through onTermination.
                    output.finish(throwing: error)
                    updates.continuation.finish(throwing: error)
                    upstream.cancelAll()
                    throw error
                  }
                }
                updates.continuation.finish()
              } catch {
                updates.continuation.finish(throwing: error)
                throw error
              }
            }
            var latest = [T?](repeating: nil, count: sources.count)
            for try await (index, value) in updates.stream {
              try Task.checkCancellation()
              latest[index] = value
              if latest.allSatisfy({ $0 != nil }) { output.yield(latest.compactMap { $0 }) }
            }
            try await group.waitForAll()
            try Task.checkCancellation()
          }
          output.finish()
        } catch { output.finish(throwing: error) }
      }
      output.onTermination = { _ in task.cancel() }
    }
  }
}
