import CoreModel
import SwiftUI
import YabaiUI

@MainActor extension LibraryScreenState {
    var appliedFilterValues: [LibraryAppliedFilter] {
        let view = gridHeading()?.view ?? .All
        return appliedLibraryFilters(state: input.filters, panels: input.filterPanels,
                                     libraryTitlesById: input.libraryTitlesById).filter { $0.panel != view.filterPanel }
    }
    public var appliedFilterCount: Int { appliedFilterValues.count }
    public var filtersEnabled: Bool {
        !input.filters.isEmpty || input.filterPanels.contains { $0.isEnabled(filterState: input.filters, filterFacets: input.filterFacets, libraryTitlesById: input.libraryTitlesById) }
    }
    public func tapAppliedFilter(at index: Int) {
        guard appliedFilterValues.indices.contains(index) else { return }
        let panel = appliedFilterValues[index].panel
        openFilters(input.filterPanels.contains(panel) ? panel : nil)
    }
    public func removeAppliedFilter(at index: Int) {
        guard appliedFilterValues.indices.contains(index) else { return }
        callbacks.onFilterStateChanged(appliedFilterValues[index].without)
    }
    var filterShownCount: Int {
        libraryShownItemCount(isPaged: paging != nil, visibleCount: input.items.count, loadedCount: itemCount,
                              filterState: input.filters, facetCounts: input.filterFacets.counts, totalCount: input.totalItemCount)
    }
}
public struct LibraryFiltersChip: View {
    let appliedCount: Int; let enabled: Bool; let selected: Bool; let divided: Bool; let onClick: () -> Void
    public init(appliedCount: Int, enabled: Bool, selected: Bool = false, divided: Bool = false, onClick: @escaping () -> Void) {
        self.divided = divided
        self.appliedCount = appliedCount; self.enabled = enabled; self.selected = selected; self.onClick = onClick
    }
    public var body: some View {
        LoopCatalogCommand("Filters", icon: .FilterList, count: appliedCount, active: selected, divided: divided, action: onClick)
            .disabled(!enabled)
            .accessibilityLabel(appliedCount > 0 ? "Filters, \(appliedCount) applied" : "Filters")
    }
}
extension LibraryScreenState {
    func makeBrowseControls() -> LibraryBrowseControlsState {
        let controls = LibraryBrowseControlsState(
            sortMode: input.sortMode, sortReversed: input.sortReversed, gridCellSizeDp: input.gridCellSizeDp,
            fadeReadItems: input.fadeReadItems, showSortOptions: input.showSortControl,
            availableSortModes: availableSortModes, lockedSortLabel: input.lockedSortLabel,
            onGridCellSizeDpChanged: { [weak self] in self?.callbacks.onGridCellSizeDpChanged($0) },
            onFadeReadItemsChanged: { [weak self] in self?.callbacks.onFadeReadItemsChanged($0) })
        if let series = input.seriesGrid { controls.updateSeriesOrder(series) }
        controls.onOptionSelected = { [weak self] section, option in
            guard let self, textEquals(section, input.seriesGrid == nil ? "sort" : "series"),
                  let mode = availableSortModes.first(where: { textEquals($0.rawValue, option) }) else { return }
            callbacks.onSortModeChanged(mode)
        }
        controls.onViewModeChanged = { [weak self] in self?.callbacks.onViewModeChanged($0) }
        return controls
    }

    func synchronizeBrowseControls(printed: Bool) {
        browseControls.updateView(gridCellSizeDp: input.gridCellSizeDp, fadeReadItems: input.fadeReadItems,
                                  coverAsPrinted: printed)
        if let series = input.seriesGrid {
            browseControls.updateSeriesOrder(series)
        } else {
            browseControls.updateSort(sortMode: input.sortMode, sortReversed: input.sortReversed, showSortOptions: input.showSortControl,
                                      availableSortModes: availableSortModes, lockedSortLabel: input.lockedSortLabel)
        }
        browseControls.onCoverAsPrintedChanged = callbacks.onCoverAsPrintedChanged
    }
}

struct LibraryBrowseSynchronization: ViewModifier {
    @Environment(\.libraryCoverAsPrinted) private var printed
    let state: LibraryScreenState

    func body(content: Content) -> some View {
        content
            .onLatest(of: state.revision, initial: true) { _, _ in synchronize() }
            .onLatest(of: state.paging?.revision ?? 0) { _, _ in synchronize() }
            .onLatest(of: printed) { _, _ in synchronize() }
    }

    private func synchronize() { state.synchronizeBrowseControls(printed: printed) }
}

public struct LibraryFilterRow: View {
    let state: LibraryScreenState
    public init(state: LibraryScreenState) { self.state = state }
    public var body: some View {
        LibraryFilterChips(state: state, browse: state.browseControls)
            .onDisappear { state.browseControls.dismiss() }
    }
}

public struct LibraryAppliedFiltersRow: View {
    let state: LibraryScreenState
    public init(state: LibraryScreenState) { self.state = state }
    public var body: some View {
        if !state.appliedFilterValues.isEmpty {
            ScrollView(.horizontal) {
                chips
            }.scrollIndicators(.hidden)
        }
    }
    var chips: some View {
                HStack(spacing: AppLayout.headingGap) {
                    ForEach(Array(state.appliedFilterValues.enumerated()), id: \.offset) { index, filter in
                        AppRemovableChip(filter.label, onClick: { state.tapAppliedFilter(at: index) }, onRemove: { state.removeAppliedFilter(at: index) })
                    }
                }
    }
}

struct LibraryFilterChips: View {
    let state: LibraryScreenState
    let browse: LibraryBrowseControlsState

    var body: some View {
        let filters = !state.input.preferIssueLabels || state.filtersEnabled || state.appliedFilterCount > 0
        let searches = state.callbacks.onSearch != nil && !state.searchApplied
        LoopCatalogGroup {
            if searches {
                LoopSearchCommand { state.callbacks.onSearch?($0) }
                    .accessibilityIdentifier("library-search")
                    .disabled(state.pickingBooks).opacity(state.pickingBooks ? AppLayout.disabledAlpha : 1)
            }
            if filters {
                LibraryFiltersChip(appliedCount: state.appliedFilterCount, enabled: state.filtersEnabled || state.saved.isFilterSheetOpen,
                                   selected: state.saved.isFilterSheetOpen, divided: searches) { state.toggleFilters() }
            }
            LibraryBrowseOptionsSelector(state: browse, catalogCommand: true, divided: filters || searches)
                .environment(\.loopScaleJacket, state.renderedItems.first.map { item in
                    AnyView(ResolvedLibraryCover(item: item, coverImageUrlProvider: state.coverURL,
                                                 imageVariant: .ShelfRow, showReadBadge: false))
                })
        }
    }
}
