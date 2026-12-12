import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureLists
import Foundation

public typealias ListItemSelection = @MainActor @Sendable (ReadableItem, AppReaderListContext?) -> Void

extension AppListsViewModel {
  public func openBookFromList(_ list: UserList, item: ReadableItem, onListItemSelected: ListItemSelection) {
    AppHomeReadingOrder(model: self).openBookFromList(list, item: item, onListItemSelected: onListItemSelected)
  }

  public func homeReadingOrderCard(
    _ ui: AppUiState, onListItemSelected: @escaping ListItemSelection, onOpenList: @escaping ListCallback
  ) async throws -> LibraryReadingOrderCard? {
    try await AppHomeReadingOrder(model: self).card(ui, onListItemSelected: onListItemSelected, onOpenList: onOpenList)
  }
}

@MainActor private struct AppHomeReadingOrder {
  let model: AppListsViewModel

  func openBookFromList(_ list: UserList, item: ReadableItem, onListItemSelected: ListItemSelection) {
    if [.User, .WantToRead, .Smart].contains(list.kind) { model.markOpened(list.id) }
    let context = list.isReadingOrder
      ? AppReaderListContext(listId: list.id, title: list.name, itemIds: list.sortedEntries().map(\.itemId))
      : nil
    onListItemSelected(item, context)
  }

  func card(
    _ ui: AppUiState, onListItemSelected: @escaping ListItemSelection, onOpenList: @escaping ListCallback
  ) async throws -> LibraryReadingOrderCard? {
    let home = await Self.home(model.lists, ui)
    try Task.checkCancellation()
    guard let home, let next = home.underWay.next.item else { return nil }
    let list = home.underWay.list
    let progress = ui.progressByItemId[next.id]
    return LibraryReadingOrderCard(
      item: next, progress: progress, overline: home.overline,
      readLabel: (progress?.fraction ?? 0) > 0 ? "Continue" : "Read", thenLine: home.thenLine,
      onRead: { [self] in
        performCardAction { self.openBookFromList(list, item: next, onListItemSelected: onListItemSelected) }
      }, onOpenList: { [self] in performCardAction { onOpenList(list.id) } })
  }

  // The library card has nonisolated callbacks. Preserve immediate main-thread taps.
  private nonisolated func performCardAction(_ action: @escaping @MainActor @Sendable () -> Void) {
    if Thread.isMainThread { MainActor.assumeIsolated { action() } }
    else { model.scope.launch { @MainActor in try Task.checkCancellation(); action() } }
  }

  @concurrent private static func home(_ lists: [UserList], _ ui: AppUiState) async -> HomeReadingOrder? {
    guard lists.contains(where: { $0.isReadingOrder && $0.lastOpenedAtEpochMillis > 0 }) else { return nil }
    return homeReadingOrder(lists, ModelStringMap(ui.items.map { ($0.id, $0) }),
                            ui.progressByItemId, ui.selectedSource)
  }
}

extension AppReaderCoordinator {
  /// Install the context before the reader opens, including clearing it for unordered lists.
  public func listItemSelection(
    update: @escaping AppUiStateUpdater, scope: TaskScope,
    refresh: @escaping ReaderProgressRefresh, failures: @escaping PendingSyncFailureReporter
  ) -> ListItemSelection {
    { [self] item, context in
      update { current in
        var state = current
        state.readerListContext = context
        return state
      }
      onItemSelected(item: item, updateState: update, scope: scope, refreshProgress: refresh,
                     onSyncFailures: failures, selectedReaderItem: nil)
    }
  }
}
