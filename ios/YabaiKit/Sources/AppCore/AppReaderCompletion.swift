import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderCore

@MainActor final class AppReaderCompletion {
  private let lookup: any ReadableItemLookup
  private let resolver: AppReaderNextItemResolver

  init(lookup: any ReadableItemLookup, resolver: AppReaderNextItemResolver) {
    self.lookup = lookup
    self.resolver = resolver
  }

  func resolve(
    state: AppUiState, scope: TaskScope,
    apply: @escaping @MainActor @Sendable (ReadableItem, ReadableItem?) -> Void
  ) -> Task<Void, Error>? {
    guard let current = state.selectedItem else { return nil }
    let order = state.readerCompletionOrder(currentItemId: current.id)
    // Match the catalog's empty result before its first SQL call.
    if order.isEmpty && !current.isSeriesContainer() && current.seriesGroupKey() == nil {
      if !scope.isCancelled { apply(current, nil) }
      return nil
    }
    return scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      let items: [ReadableItem]
      if order.isEmpty {
        items = try await lookup.getSeriesMemberItems(item: current)
      } else {
        items = listCompletionCandidates(
          found: try await lookup.getItemsByIds(itemIds: order),
          fallbackItems: state.items, orderedItemIds: order)
      }
      try Task.checkCancellation()
      apply(current, try resolver.nextUnreadAfter(currentItem: current, items: items, orderedItemIds: order))
    }
  }

  func start(
    state: AppUiState, scope: TaskScope, apply: @escaping @MainActor @Sendable (ReadableItem) -> Void
  ) -> Task<Void, Error>? {
    guard let id = state.readerCompletionState?.nextItemId else { return nil }
    return scope.launch { @MainActor [lookup] in
      try Task.checkCancellation()
      let next = try await lookup.getItemById(itemId: id) ?? state.items.first { textEquals($0.id, id) }
      try Task.checkCancellation()
      if let next { apply(next) }
    }
  }
}
