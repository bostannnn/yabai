import CoreModel
import SwiftUI
import YabaiUI

extension LibraryScreenState {
  var filtersExplainEmptyGrid: Bool {
    !input.filters.isEmpty && !(input.catalogCountKnown && input.totalItemCount == 0)
  }

  /// Only replace the toolbar retry when the same action is visible in the empty grid.
  package var showsInlineConnectionRetry: Bool {
    itemCount == 0 && !loading && pagingRetry == nil && input.sourceUnreachable
      && !input.sourceNotConnected && callbacks.onRetrySource != nil
      && !filtersExplainEmptyGrid && trimmed(input.searchQuery).isEmpty
  }

  var showsEmptyCatalog: Bool {
    itemCount == 0 && input.source != .LOCAL && input.showSortControl
      && !input.sourceNotConnected && !input.sourceUnreachable
      && !filtersExplainEmptyGrid && trimmed(input.searchQuery).isEmpty
  }

  var emptyCatalogSync: (@MainActor @Sendable () -> Void)? {
    guard showsEmptyCatalog, let action = refresh.action, action.enabled, !action.refreshing else { return nil }
    return { [weak self, viewportID, source = input.source] in
      guard let self, self.viewportID == viewportID, self.input.source == source,
        self.showsEmptyCatalog, let current = self.refresh.action, current.enabled, !current.refreshing
      else { return }
      current.onRefresh()
    }
  }

  var catalogRetry: (@MainActor @Sendable () -> Void)? {
    guard input.catalogRefreshFailed, showsEmptyCatalog,
      let action = refresh.action, action.enabled, !action.refreshing
    else { return nil }
    return { [weak self, viewportID, source = input.source] in
      guard let self, self.viewportID == viewportID, self.input.source == source,
        self.input.catalogRefreshFailed, self.showsEmptyCatalog,
        let current = self.refresh.action, current.enabled, !current.refreshing
      else { return }
      current.onRefresh()
    }
  }

  /// The action belongs to the displayed visit and window, even while the next grid transitions in.
  package var pagingRetry: (@MainActor @Sendable () -> Void)? {
    guard let paging, paging.failure != nil, !paging.isLoading else { return nil }
    return { [weak self, weak paging, viewportID] in
      guard let self, self.viewportID == viewportID, self.paging === paging else { return }
      paging?.retry()
    }
  }
}

extension LibraryScreen {
  /// The screen's empty/loading branch, also rendered by the owner-level instrumentation port.
  @ViewBuilder func emptyGridContent(columns: Int) -> some View {
    if let retry = state.pagingRetry {
      AppEmptyState(
        "Couldn’t load books", body: "Try again to read the saved catalog on this device.",
        actions: { AppButton("Try again", action: retry) })
    } else if state.loading {
      LoadingLibraryState(columns: columns)
    } else if let retry = state.catalogRetry {
      AppEmptyState(
        "Couldn’t refresh the library",
        body: "Try again or check the server details in Settings.",
        actions: { AppButton("Try again", action: retry) })
    } else {
      let view = state.input.filters.libraryView(state.input.source)
      LibraryEmptyState(
        source: state.input.source, searchActive: !trimmed(state.input.searchQuery).isEmpty,
        filtersActive: state.filtersExplainEmptyGrid,
        view: state.input.filters.besides(view).isEmpty ? view : nil,
        sourceUnreachable: state.input.sourceUnreachable,
        sourceNotConnected: state.input.sourceNotConnected, callbacks: state.callbacks,
        onSyncLibrary: state.emptyCatalogSync)
    }
  }
}

/// A failed append or refresh leaves the existing grid and its scroll position intact.
struct LibraryPagingNotice: View {
  @Environment(\.appTheme) private var theme
  let state: LibraryScreenState

  var body: some View {
    if state.itemCount > 0, let retry = state.pagingRetry {
      AppSnackbar(
        message: .init(text: "Couldn’t load books", actionLabel: "Try again", onAction: retry),
        actionContentColor: theme.colors[.inverseOnSurface].color
      ).padding(.horizontal, AppLayout.gutter).padding(.vertical, AppLayout.smallGap)
    }
  }
}
