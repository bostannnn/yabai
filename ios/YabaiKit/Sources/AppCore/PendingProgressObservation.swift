import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderCore

private let pendingProgressDebounceMillis: Int64 = 1_500

struct PendingProgressObservation: Sendable {
  let pendingSyncKeys: [PendingRemoteSyncKey]
  let progressByItemId: ModelStringMap<ReaderProgressSnapshot>
  let journalSnapshot: JournalSnapshot
  let catalog: PendingCatalog
  let reachabilityBySource: ModelOrderedMap<SourceType, SourceConnectivityState>
  let resolvablePendingItemIds: ModelStringSet
  let isCatalogComplete: Bool
  let heldItemIds: ModelStringSet

  // Catalog-only metadata changes do not restart the window.
  func matches(_ next: Self) -> Bool {
    pendingSyncKeys == next.pendingSyncKeys
      && resolvablePendingItemIds == next.resolvablePendingItemIds
      && reachabilityBySource == next.reachabilityBySource
      && progressByItemId == next.progressByItemId && journalSnapshot == next.journalSnapshot
      && isCatalogComplete == next.isCatalogComplete && heldItemIds == next.heldItemIds
  }
}

/// One combine and debounce per observation. Only the pending delay is replaceable.
/// A flush already in progress runs to completion before the next value is collected.
struct PendingProgressObserver: Sendable {
  let progress: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>
  let journal: ModelFlow<JournalSnapshot>
  let catalog: ModelFlow<[ReadableItem]>
  let reachability: CurrentValueFlow<ModelOrderedMap<SourceType, SourceConnectivityState>>
  let hydrated: RepositoryStateFlow<Bool>
  let openItems: CurrentValueFlow<ModelStringSet>
  let sleep: @Sendable (Int64) async throws -> Void

  func run(
    scope: TaskScope,
    collect: @escaping @Sendable (PendingProgressObservation) async throws -> Int64?
  ) async throws {
    let inputs = PendingProgressInputs()
    try await withThrowingDiscardingTaskGroup { group in
      group.addTask {
        for try await value in progress { await inputs.receive(.progress(value)) }
      }
      group.addTask {
        for try await value in journal { await inputs.receive(.journal(value)) }
      }
      group.addTask {
        for try await value in catalog { await inputs.receive(.catalog(value)) }
      }
      group.addTask {
        for try await value in reachability { await inputs.receive(.reachability(value)) }
      }
      group.addTask {
        for try await value in hydrated { await inputs.receive(.hydrated(value)) }
      }
      group.addTask {
        for try await value in openItems { await inputs.receive(.open(value)) }
      }
      group.addTask {
        var timer: Task<Void, Error>?
        defer { timer?.cancel() }
        for try await event in inputs.events.stream {
          try Task.checkCancellation()
          let generation: UInt64
          let delay: Int64
          switch event {
          case .changed:
            generation = await inputs.takeGeneration()
            delay = pendingProgressDebounceMillis
          case .settled(let observation, let expected):
            guard let remaining = try await collect(observation) else { continue }
            generation = expected
            delay = remaining
          }
          timer?.cancel()
          timer = scope.launch {
            do {
              try Task.checkCancellation()
              try await sleep(delay)
              try Task.checkCancellation()
              await inputs.fire(generation)
            } catch {
              if !Task.isCancelled { inputs.events.continuation.finish(throwing: error) }
              throw error
            }
          }
        }
        try Task.checkCancellation()
      }
    }
    try Task.checkCancellation()
  }
}

private actor PendingProgressInputs {
  enum Input {
    case progress(ModelStringMap<ReaderProgressSnapshot>)
    case journal(JournalSnapshot)
    case catalog([ReadableItem])
    case reachability(ModelOrderedMap<SourceType, SourceConnectivityState>)
    case hydrated(Bool)
    case open(ModelStringSet)
  }
  enum Event: Sendable {
    case changed
    case settled(PendingProgressObservation, UInt64)
  }
  let events = AsyncThrowingStream<Event, Error>.makeStream()
  private var progress: ModelStringMap<ReaderProgressSnapshot>?
  private var journal: JournalSnapshot?
  private var catalog: PendingCatalog?
  private var reachability: ModelOrderedMap<SourceType, SourceConnectivityState>?
  private var hydrated: Bool?
  private var open: ModelStringSet?
  private var last: PendingProgressObservation?
  private var generation: UInt64 = 0
  private var changeQueued = false

  func receive(_ input: Input) {
    switch input {
    case .progress(let value): progress = value
    case .journal(let value): journal = value
    case .catalog(let value):
      if catalog?.items != value { catalog = PendingCatalog(value) }
    case .reachability(let value): reachability = value
    case .hydrated(let value): hydrated = value
    case .open(let value): open = value
    }
    guard let progress, let journal, let catalog, let reachability, let hydrated, let open else { return }
    let keys = pendingSyncKeys(progressByItemId: progress, journalSnapshot: journal)
    let observation = PendingProgressObservation(
      pendingSyncKeys: keys, progressByItemId: progress, journalSnapshot: journal,
      catalog: catalog, reachabilityBySource: reachability,
      resolvablePendingItemIds: catalog.resolvable(ModelStringSet(keys.lazy.map(\.itemId))), isCatalogComplete: hydrated,
      heldItemIds: progress.heldAtBookEnd(openItemIds: open))
    guard last?.matches(observation) != true else { return }
    last = observation
    generation &+= 1
    // Keep at most one pending change while collect is suspended in a push.
    if !changeQueued {
      changeQueued = true
      events.continuation.yield(.changed)
    }
  }

  func takeGeneration() -> UInt64 {
    changeQueued = false
    return generation
  }

  func fire(_ expected: UInt64) {
    guard !Task.isCancelled, generation == expected, let last else { return }
    events.continuation.yield(.settled(last, expected))
  }
}
