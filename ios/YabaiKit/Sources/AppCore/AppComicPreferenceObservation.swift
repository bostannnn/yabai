import CoreModel
import FeatureReaderCore
import OSLog

extension ModelStringMap where Value == ReaderSessionSnapshot {
  func comicOverrides<T>(_ restore: (ReaderSessionSnapshot) -> T?) -> ModelStringMap<T> {
    ModelStringMap<T>(compactMap { key, session in restore(session).map { (key, $0) } })
  }
}

// Kotlin's SupervisorJob keeps the state collector alive if catalog observation or a write fails.
func observeComicPreferences<P>(
  alreadyPublished: P?, loaded: CurrentValueFlow<Bool>,
  preferences: CurrentValueFlow<P>, items: ModelFlow<[ReadableItem]>,
  sessions: CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>,
  publish: @escaping @MainActor @Sendable (P) -> Void,
  reconcile: @escaping @Sendable (P, [ReadableItem], ModelStringMap<ReaderSessionSnapshot>) async throws -> Void
) async {
  await withThrowingTaskGroup(of: Void.self) { group in
    group.addTask {
      var first = true
      for try await value in preferences {
        try Task.checkCancellation()
        defer { first = false }
        if first, value == alreadyPublished { continue }
        try await MainActor.run {
          // Both controllers apply state synchronously here. Cancellation can race the actor hop.
          try Task.checkCancellation()
          publish(value)
        }
      }
    }
    group.addTask {
      let latest = ComicInputs<P>()
      try await withThrowingDiscardingTaskGroup { collectors in
        collectors.addTask {
          // Subscribe after the first successful read. Even an empty snapshot is then real.
          for try await ready in loaded where ready { break }
          try Task.checkCancellation()
          for try await value in preferences { await latest.setPreferences(value) }
        }
        collectors.addTask {
          for try await value in items { await latest.setItems(value) }
        }
        collectors.addTask {
          for try await value in sessions { await latest.setSessions(value) }
        }
        collectors.addTask {
          for await (preferences, items, sessions) in latest.updates.stream {
            try Task.checkCancellation()
            try await reconcile(preferences, items, sessions)
          }
        }
      }
    }
    while let result = await group.nextResult() {
      if case .failure(let error) = result, !Task.isCancelled, !isCancellation(error) {
        Logger(subsystem: "yabai", category: "comicPreferences").error(
          "Comic preferences observation failed: \(error.localizedDescription)")
      }
    }
  }
}

// Wait for all three initial emissions. While a plan is being applied, keep one complete
// latest input so a slow write cannot queue old catalogs or lose an update from another flow.
private actor ComicInputs<P: Sendable> {
  typealias Sessions = ModelStringMap<ReaderSessionSnapshot>
  let updates = AsyncStream<(P, [ReadableItem], Sessions)>.makeStream(bufferingPolicy: .bufferingNewest(1))
  private var preferences: P?
  private var items: [ReadableItem]?
  private var sessions: Sessions?

  func setPreferences(_ value: P) { preferences = value; emit() }
  func setItems(_ value: [ReadableItem]) { items = value; emit() }
  func setSessions(_ value: Sessions) { sessions = value; emit() }

  private func emit() {
    guard let preferences, let items, let sessions else { return }
    updates.continuation.yield((preferences, items, sessions))
  }
}
