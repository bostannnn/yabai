import CoreModel
import FeatureLists
import YabaiUI

public typealias ListsToast = @MainActor @Sendable (AppToastMessage) -> Void

public func shelfFailureToast(_ show: @escaping ListsToast) -> ListCallback {
  { show(AppToastMessage(text: $0, icon: .error)) }
}

public func smartSpecFromFilters(_ filters: LibraryFilterState, _ uiState: AppUiState) -> SmartListSpec {
  smartSpecFromFilters(filters, source: uiState.selectedSource, sourceItems: uiState.sourceItems)
}

extension AppListsViewModel {
  public func saveFiltersChoice(_ filters: LibraryFilterState, _ uiState: AppUiState) -> SaveFiltersChoice {
    SaveFiltersChoice(spec: smartSpecFromFilters(filters, uiState), source: uiState.selectedSource,
                      keepsRuledLists: keepsRuledLists)
  }

  public func saveFiltersAsList(
    _ choice: SaveFiltersChoice, name: String, server: NewListServer?,
    onDismiss: () -> Void, onOpenList: @escaping ListCallback,
    onCreated: ListCallback? = nil, toast: @escaping ListsToast
  ) {
    onDismiss()
    createSmartList(
      name, spec: choice.saved(on: server), order: .DateAdded, onServer: server?.sourceType,
      onCreated: { id in
        if let onCreated { onCreated(id); return }
        toast(AppToastMessage(text: "Saved to Lists", icon: .added, actionLabel: "Open",
                              onAction: { onOpenList(id) }))
      }, onFailure: shelfFailureToast(toast))
  }
}
