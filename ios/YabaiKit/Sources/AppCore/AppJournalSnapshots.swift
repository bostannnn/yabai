import CoreCommon
import CoreModel

/// StateFlow with WhileSubscribed(120_000). A stopped producer retains its last
/// snapshot for replay. It reads the current catalog again on the next subscription.
public struct AppJournalSnapshots: AsyncSequence, Sendable {
  public typealias Element = JournalSnapshot?
  private let latest = CurrentValueFlow<JournalSnapshot?>(nil)
  private let sharing: JournalSharing
  private let scope: TaskScope

  @MainActor init(repository: any JournalRepository, items: ModelFlow<[ReadableItem]>, scope: TaskScope) {
    self.scope = scope
    sharing = JournalSharing(repository: repository, items: items, scope: scope, latest: latest)
  }

  public var value: JournalSnapshot? { latest.value }
  public func makeAsyncIterator() -> ModelFlow<Element>.AsyncIterator {
    let stream = AsyncThrowingStream<Element, Error>(bufferingPolicy: .bufferingNewest(1)) { output in
      let listener = scope.launch { @MainActor [sharing, latest] in
        defer { output.finish() }
        try Task.checkCancellation()
        sharing.subscribe()
        defer { sharing.unsubscribe() }
        for try await snapshot in latest {
          try Task.checkCancellation()
          if case .terminated = output.yield(snapshot) { return }
        }
      }
      output.onTermination = { _ in listener.cancel() }
    }
    return stream.makeAsyncIterator()
  }
}

@MainActor private final class JournalSharing {
  private let repository: any JournalRepository
  private let items: ModelFlow<[ReadableItem]>
  private let scope: TaskScope
  private let latest: CurrentValueFlow<JournalSnapshot?>
  private var subscribers = 0
  private var producer: Task<Void, Error>?
  private var timeout: Task<Void, Error>?

  init(repository: any JournalRepository, items: ModelFlow<[ReadableItem]>, scope: TaskScope,
       latest: CurrentValueFlow<JournalSnapshot?>) {
    self.repository = repository
    self.items = items
    self.scope = scope
    self.latest = latest
  }

  func subscribe() {
    subscribers += 1
    timeout?.cancel()
    timeout = nil
    guard producer == nil else { return }
    producer = scope.launch { [repository, items, latest] in
      try Task.checkCancellation()
      for try await snapshot in repository.observeSnapshotForCatalog(catalogItems: items) {
        try Task.checkCancellation()
        latest.set(snapshot)
      }
    }
  }

  func unsubscribe() {
    subscribers -= 1
    guard subscribers == 0, !scope.isCancelled else { return }
    timeout = scope.launch { @MainActor [weak self] in
      try await Task.sleep(for: .milliseconds(120_000))
      try Task.checkCancellation()
      self?.producer?.cancel()
      self?.producer = nil
    }
  }
}
