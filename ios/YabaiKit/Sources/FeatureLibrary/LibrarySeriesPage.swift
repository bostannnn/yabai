import CoreModel
import Observation
import SwiftUI
import YabaiUI

/// A pushed page's content, without a route or NavigationStack. The host retains this screen owner.
@MainActor @Observable public final class LibrarySeriesPageState {
  public let screen: LibraryScreenState
  public private(set) var series: ReadableItem
  /// Complete series pool for search. The header/card use the host's current visible input, as Kotlin does.
  public private(set) var issues: [ReadableItem]
  /// The host supplies the journal estimate for the current issue and updates it with the visible input.
  public var timeLeftMillis: Int64?
  public let description: LibraryExpandableTextState
  public init(series: ReadableItem, issues: [ReadableItem], screen: LibraryScreenState, timeLeftMillis: Int64? = nil) {
    self.series = series; self.issues = issues; self.screen = screen
    self.timeLeftMillis = timeLeftMillis
    description = .init(text: series.description.map(plainTextDescription) ?? "")
    configure(screen.input)
  }
  public var header: LibraryHeader {
    .init(title: series.title, summary: librarySeriesSummary(issues: screen.input.items, progressByItemId: screen.input.actionContext.progressByItemId,
      onDevice: screen.input.actionContext.locallyAvailableItemIds))
  }
  public var navigationTitle: String? { screen.input.header != nil && screen.headerTitleVisible ? nil : series.title }
  public var next: LibrarySeriesNext? {
    librarySeriesNextIssue(issues: screen.input.items, progressByItemId: screen.input.actionContext.progressByItemId)
  }
  public var searchContext: LibrarySearchPanelHostModel {
    librarySearchPanelHostModel(sourceItems: issues, visibleItems: screen.renderedItems,
      isSeriesBrowseActive: true, query: screen.input.searchQuery, contextTitle: series.title, source: series.sourceType)
  }
  public func update(series: ReadableItem, issues: [ReadableItem], input: LibraryScreenInput, timeLeftMillis: Int64? = nil) {
    self.series = series; self.issues = issues
    self.timeLeftMillis = timeLeftMillis
    description.update(series.description.map(plainTextDescription) ?? "")
    configure(input)
  }
  private func configure(_ input: LibraryScreenInput) {
    var input = input
    input.header = trimmed(input.searchQuery).isEmpty
      ? .init(title: series.title, summary: librarySeriesSummary(issues: input.items, progressByItemId: input.actionContext.progressByItemId,
      onDevice: input.actionContext.locallyAvailableItemIds))
      : nil
    input.showSortControl = false; input.preferIssueLabels = true
    input.catalogKind = nil; input.searchPool = []
    // Keep an active reader's place. An untouched series opens directly on the issue grid.
    let progress = input.actionContext.progressByItemId
    input.hasTopContent = trimmed(input.searchQuery).isEmpty
      && input.items.contains { progress[$0.id]?.hasStarted == true || progress[$0.id]?.isComplete == true }
      && librarySeriesNextIssue(issues: input.items, progressByItemId: progress) != nil
    screen.update(input)
  }
  /// Feed later coherent result changes through the existing search owner's update method.
  public func makeSearchPanel(onQueryChanged: @escaping (String) -> Void,
                              onClosed: @escaping (LibrarySearchPanelOutcome) -> Void = { _ in }) -> LibrarySearchPanelState {
    .init(query: screen.input.searchQuery, source: series.sourceType, sourceItems: issues,
          results: screen.renderedItems, contextTitle: series.title, isSeriesBrowseActive: true,
          filters: screen.input.filters, panels: screen.input.filterPanels,
          progress: screen.effectiveContext.progressByItemId, localIDs: screen.effectiveContext.locallyAvailableItemIds,
          coverURL: screen.coverURL, onCoverVisible: screen.onCoverVisible, onQueryChanged: onQueryChanged,
          onFiltersChanged: screen.callbacks.onFilterStateChanged, onOpenItem: screen.callbacks.onItemSelected, onClosed: onClosed)
  }
}

public struct LibrarySeriesPage: View {
  @Environment(\.dynamicTypeSize) private var type
  let state: LibrarySeriesPageState
  let connectivity: AnyView?
  let downloads: AnyView?
  let clearSearch: (() -> Void)?
  let openSearch: (() -> Void)?
  public init(
    state: LibrarySeriesPageState, connectivity: AnyView? = nil, downloads: AnyView? = nil,
    clearSearch: (() -> Void)? = nil, openSearch: (() -> Void)? = nil
  ) {
    self.state = state
    self.connectivity = connectivity
    self.downloads = downloads
    self.clearSearch = clearSearch
    self.openSearch = openSearch
  }
  private var slots: LibraryScreenSlots {
    var slots = LibraryScreenSlots()
    slots.topContent = { _ in AnyView(LibrarySeriesPageTopContent(state: state)) }
    if let openSearch {
      slots.headingActions = { screen in
        let layout = type >= .xxxLarge || screen.filtersEnabled
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.headingGap))
          : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
        return AnyView(layout {
          AppSearchField(query: Binding(get: { screen.input.searchQuery }, set: { _ in clearSearch?() }),
                         placeholder: "Title or number", contentDescription: "Search this series", onClick: openSearch)
          LibraryFilterRow(state: screen)
        })
      }
    }
    return slots
  }
  public var body: some View {
    AppBackground { LibraryScreen(state: state.screen, slots: slots) }
      .modifier(LibrarySeriesBar(state: state, connectivity: connectivity,
                                 downloads: downloads, clearSearch: clearSearch))
  }
}

private struct LibrarySeriesBar: ViewModifier {
  let state: LibrarySeriesPageState
  let connectivity: AnyView?
  let downloads: AnyView?
  let clearSearch: (() -> Void)?

  func body(content: Content) -> some View {
    content.appTopBar(title: state.navigationTitle ?? "Series", surfaceVisible: !state.screen.headerTitleVisible) {
      if state.screen.selectionMode { LibrarySelectionTopBar(state: state.screen) }
      else if let clearSearch { AppIconButton(.ArrowBack, label: "Back", action: clearSearch) }
    } actions: {
      if !state.screen.selectionMode {
        AppIconButton(.MenuBook, label: "Series details") {
          state.screen.effectiveContext.onOpenItemPage(state.series)
        }
        connectivity
        downloads
        LibraryTopBarMoreMenu(onImportFile: { state.screen.callbacks.onImportFile?() }, refresh: state.screen.refresh.action) {
          state.screen.startSelection()
        }
      }
    }
  }
}
public struct LibrarySeriesPageTopContent: View {
  let state: LibrarySeriesPageState
  public init(state: LibrarySeriesPageState) { self.state = state }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      if let next = state.next {
        LibrarySeriesReadingCard(next: next, progress: state.screen.effectiveContext.progressByItemId[next.item.id],
          gridMetrics: .init(cellSizeDp: LibraryCoverSize.Small.cellSizeDp),
          coverImageUrlProvider: state.screen.coverURL, onCoverVisible: state.screen.onCoverVisible,
          onItemSelected: state.screen.callbacks.onItemSelected, actionContext: state.screen.effectiveContext,
          timeLeftMillis: state.timeLeftMillis)
      }
    }
  }
}
