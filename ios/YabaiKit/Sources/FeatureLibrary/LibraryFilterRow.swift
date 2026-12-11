import CoreModel
import SwiftUI
import YabaiUI

@MainActor extension LibraryScreenState {
    var appliedFilterValues: [LibraryAppliedFilter] { appliedLibraryFilters(state: input.filters, panels: input.filterPanels, libraryTitlesById: input.libraryTitlesById) }
    public var appliedFilterCount: Int { appliedFilterValues.count }
    public var filtersEnabled: Bool {
        !input.filters.isEmpty || input.filterPanels.contains { $0.isEnabled(filterState: input.filters, filterFacets: input.filterFacets, libraryTitlesById: input.libraryTitlesById) }
    }
    public var availableSortModes: [LibrarySortMode] {
        LibrarySortMode.allCases.filter { mode in
            switch mode {
            case .ISSUE_COUNT: input.sortMode == mode || renderedItems.contains { $0.issueCount != nil }
            case .PAGES: input.sortMode == mode || renderedItems.contains { input.pageCounts.pageCountOf(item: $0) != nil }
            default: true
            }
        }
    }
    public func tapAppliedFilter(at index: Int) {
        guard appliedFilterValues.indices.contains(index) else { return }
        openFilters(appliedFilterValues[index].panel)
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
    let appliedCount: Int; let enabled: Bool; let selected: Bool; let onClick: () -> Void
    public init(appliedCount: Int, enabled: Bool, selected: Bool = false, onClick: @escaping () -> Void) {
        self.appliedCount = appliedCount; self.enabled = enabled; self.selected = selected; self.onClick = onClick
    }
    public var body: some View {
        AppChip("Filters", selected: selected, enabled: enabled, badgeCount: appliedCount, leadingIcon: .FilterList, onClick: onClick)
            .accessibilityLabel(appliedCount > 0 ? "Filters, \(appliedCount) applied" : "Filters")
    }
}
/// Heading actions only: the existing AppSectionHeading retains the catalog count.
public struct LibraryFilterRow: View {
    @Environment(\.libraryCoverAsPrinted) private var printed
    let state: LibraryScreenState
    @State private var browse: LibraryBrowseControlsState
    public init(state: LibraryScreenState) {
        self.state = state
        let input = state.input
        _browse = State(initialValue: LibraryBrowseControlsState(sortMode: input.sortMode, gridCellSizeDp: input.gridCellSizeDp,
            fadeReadItems: input.fadeReadItems, showSortOptions: input.showSortControl, availableSortModes: state.availableSortModes,
            lockedSortLabel: input.lockedSortLabel, onSortModeChanged: { state.callbacks.onSortModeChanged($0) },
            onGridCellSizeDpChanged: { state.callbacks.onGridCellSizeDpChanged($0) }, onFadeReadItemsChanged: { state.callbacks.onFadeReadItemsChanged($0) },
            onCoverAsPrintedChanged: state.callbacks.onCoverAsPrintedChanged))
    }
    public var body: some View {
        HStack(spacing: AppLayout.headingGap) {
            LibraryFiltersChip(appliedCount: state.appliedFilterCount, enabled: state.filtersEnabled) { state.openFilters(nil) }
            LibraryBrowseOptionsSelector(state: browse)
        }.onChange(of: state.revision, initial: true) { _, _ in synchronize() }
            .onChange(of: state.paging?.revision ?? 0) { _, _ in synchronize() }
            .onChange(of: printed) { _, _ in synchronize() }
    }
    private func synchronize() {
        let input = state.input
        browse.updateView(gridCellSizeDp: input.gridCellSizeDp, fadeReadItems: input.fadeReadItems, coverAsPrinted: printed)
        browse.updateSort(sortMode: input.sortMode, showSortOptions: input.showSortControl, availableSortModes: state.availableSortModes, lockedSortLabel: input.lockedSortLabel)
        browse.onOptionSelected = { section, option in
            if textEquals(section, "sort"), let mode = state.availableSortModes.first(where: { textEquals($0.rawValue, option) }) { state.callbacks.onSortModeChanged(mode) }
        }
        browse.onViewModeChanged = { state.callbacks.onViewModeChanged($0) }
        browse.onCoverAsPrintedChanged = state.callbacks.onCoverAsPrintedChanged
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
