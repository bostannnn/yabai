import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureLists

/// One instance per KeepListBooksDownloaded effect. The app-run deduplication set lives longer.
@MainActor public final class AppListDownloads {
  private let model: AppListsViewModel
  private let scope: TaskScope
  private let sleep: @Sendable (Int64) async throws -> Void
  private var job: Task<Void, Error>?
  private var last: Inputs?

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
    job?.cancel()
    job = nil
    last = nil
  }

  @discardableResult public func update(
    _ ui: AppUiState, onQueue: @escaping @MainActor @Sendable ([ReadableItem]) -> Void
  ) -> Task<Void, Error>? {
    let lists = model.lists
    guard lists.contains(where: \.keepNextDownloaded) else { stop(); return nil }
    let key = Inputs(lists: lists, items: ui.items, progress: ui.progressByItemId,
                     onDevice: ui.locallyAvailableRemoteItemIds)
    if key == last { return job }
    job?.cancel()
    last = key
    job = scope.launch { @MainActor [model, sleep] in
      try await sleep(1_000)
      try Task.checkCancellation()
      let candidates = try await Self.queue(lists, ui, asked: model.keepDownloadedAsked)
      try Task.checkCancellation()
      let fresh = candidates.filter {
        !ui.downloadingRemoteItemIds.contains($0.id) && model.keepDownloadedAsked.insert($0.id)
      }
      let batches = Dictionary(grouping: fresh, by: \.sourceType)
      for source in ModelOrderedSet(fresh.map(\.sourceType)) {
        if let batch = batches[source] { onQueue(batch) }
      }
    }
    return job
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
  /// Line 38 supplies its state closures, lifetime and connectivity policy to this silent enqueue.
  public func keepDownloadedAction(
    state: @escaping AppUiStateProvider, update: @escaping AppUiStateUpdater, scope: TaskScope,
    canSchedule: @escaping @Sendable (SourceType) -> Bool
  ) -> @MainActor @Sendable ([ReadableItem]) -> Void {
    { [self] items in
      onDownloadRemoteItems(stateProvider: state, updateState: update, scope: scope,
                            items: items, canScheduleSource: canSchedule) { [self] result in
        // A manual download can win after the list took its snapshot.
        guard result.outcome == .AlreadyQueued, items.count > 1 else { return }
        for item in items {
          onDownloadRemoteItem(stateProvider: state, updateState: update, scope: scope,
                               item: item, canScheduleSource: canSchedule)
        }
      }
    }
  }
}
