import CoreCommon
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureLists

public enum KeepDownloadedResult: Sendable {
  case accepted([String])
  case failed(DownloadQueueActionResult?)
}

public typealias KeepDownloadedCallback = @MainActor @Sendable (KeepDownloadedResult) -> Void

/// One instance per KeepListBooksDownloaded effect. The app-run deduplication set lives longer.
@MainActor public final class AppListDownloads {
  private let model: AppListsViewModel
  private let scope: TaskScope
  private let sleep: @Sendable (Int64) async throws -> Void
  private var job: Task<Void, Error>?
  private var generation: UInt64 = 0
  private var last: Inputs?
  private var downloading: ModelStringSet = []

  private struct Inputs: Equatable, Sendable {
    let lists: [UserList]
    let items: [ReadableItem]
    let progress: ModelStringMap<ItemProgressSummary>
    let onDevice: ModelStringSet
  }

  public init(
    model: AppListsViewModel, scope: TaskScope,
    sleep: @escaping @Sendable (Int64) async throws -> Void = { try await Task.sleep(for: .milliseconds($0)) }
  ) {
    self.model = model
    self.scope = scope
    self.sleep = sleep
  }

  public func stop() {
    generation &+= 1
    job?.cancel()
    job = nil
    last = nil
  }

  @discardableResult public func update(
    _ ui: AppUiState,
    onQueue: @escaping @MainActor @Sendable ([ReadableItem], @escaping KeepDownloadedCallback) -> Void
  ) -> Task<Void, Error>? {
    let lists = model.lists
    guard lists.contains(where: \.keepNextDownloaded) else { stop(); return nil }
    downloading = ui.downloadingRemoteItemIds
    let key = Inputs(lists: lists, items: ui.items, progress: ui.progressByItemId,
                     onDevice: ui.locallyAvailableRemoteItemIds)
    if key == last { return job }
    job?.cancel()
    generation &+= 1
    let ticket = generation
    last = key
    job = scope.launch { @MainActor [self] in
      try await sleep(1_000)
      try Task.checkCancellation()
      let candidates = try await Self.queue(lists, ui, asked: model.keepDownloadedAsked)
      try Task.checkCancellation()
      let fresh = candidates.filter {
        !downloading.contains($0.id) && !model.keepDownloadedAsked.contains($0.id)
      }
      let batches = Dictionary(grouping: fresh, by: \.sourceType)
      for source in ModelOrderedSet(fresh.map(\.sourceType)) {
        guard let batch = batches[source] else { continue }
        submit(batch, ticket: ticket, retry: true, onQueue: onQueue)
      }
    }
    return job
  }

  private func submit(
    _ batch: [ReadableItem], ticket: UInt64, retry: Bool,
    onQueue: @escaping @MainActor @Sendable ([ReadableItem], @escaping KeepDownloadedCallback) -> Void
  ) {
    // A batch split by a concurrent manual download can report several failures.
    var handledFailure = false
    onQueue(batch) { [weak self, model] result in
      if case .accepted(let ids) = result {
        for id in ids { model.keepDownloadedAsked.insert(id) }
        return
      }
      guard let self, generation == ticket, !handledFailure else { return }
      handledFailure = true
      guard retry else { last = nil; return }
      scope.launch { @MainActor [self] in
        try await sleep(1_000)
        try Task.checkCancellation()
        guard generation == ticket else { return }
        let remaining = batch.filter {
          !downloading.contains($0.id) && !model.keepDownloadedAsked.contains($0.id)
        }
        if !remaining.isEmpty { submit(remaining, ticket: ticket, retry: false, onQueue: onQueue) }
      }
    }
  }

  @concurrent private static func queue(
    _ lists: [UserList], _ ui: AppUiState, asked: ModelStringSet
  ) async throws -> [ReadableItem] {
    try booksToKeepDownloaded(
      lists: lists, itemsById: ModelStringMap(ui.items.map { ($0.id, $0) }),
      progressByItemId: ui.progressByItemId, onDevice: ui.locallyAvailableRemoteItemIds, asked: asked)
  }
}

extension AppRemoteDownloadController {
  /// A list stays quiet on success and when a manual download wins the race.
  public func keepDownloadedAction(
    state: @escaping AppUiStateProvider, update: @escaping AppUiStateUpdater, scope: TaskScope,
    canSchedule: @escaping @Sendable (SourceType) -> Bool,
    onResult: @escaping KeepDownloadedCallback = { _ in }
  ) -> @MainActor @Sendable ([ReadableItem]) -> Void {
    @MainActor func submit(_ items: [ReadableItem]) {
      var reported = false
      let task = self.onDownloadRemoteItems(
        stateProvider: state, updateState: update, scope: scope,
        items: items, canScheduleSource: canSchedule
      ) { [self] result in
        reported = true
        if result.outcome == .AlreadyQueued {
          if items.count > 1 { for item in items { submit([item]) } }
        } else if result.isError {
          onResult(.failed(result))
        } else if result.outcome == .Queued, let id = result.entryId {
          if items.count == 1, let item = items.first, !item.isSeriesContainer() {
            onResult(.accepted([item.id]))
            return
          }
          // A batch can omit stored files. Only the newly committed entry identifies its members.
          scope.launch { @MainActor in
            var entries = self.observeEntries().makeAsyncIterator()
            let snapshot = try await entries.next()
            try Task.checkCancellation()
            // If history was cleared, leave the books eligible. The submission itself succeeded.
            if let entry = snapshot?.entries.first(where: { $0.id == id }) {
              onResult(.accepted(entry.actionItemIds))
            }
          }
        }
      }
      scope.launch { @MainActor in
        do { try await task.value }
        catch {
          try Task.checkCancellation()
          if isCancellation(error) { throw CancellationError() }
          // A later connectivity probe can fail after the queue has already accepted the batch.
          if !reported { onResult(.failed(nil)) }
        }
      }
    }
    return submit
  }
}
