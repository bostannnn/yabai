import CoreModel
import SwiftUI
import YabaiUI

@MainActor extension LibraryScreenState {
    var appliedFilterValues: [LibraryAppliedFilter] { appliedLibraryFilters(state: input.filters, panels: input.filterPanels, libraryTitlesById: input.libraryTitlesById) }
    public var appliedFilterCount: Int { appliedFilterValues.count }
    public var filtersEnabled: Bool {
        !input.filters.isEmpty || input.filterPanels.contains { $0.isEnabled(filterState: input.filters, filterFacets: input.filterFacets, libraryTitlesById: input.libraryTitlesById) }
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
@MainActor @ViewBuilder func libraryHeadingContent(_ heading: LibraryGridHeading?, actions: AnyView?) -> some View {
    if let heading, let actions {
        LibraryHeadingLayout {
            ViewThatFits(in: .horizontal) {
                AppSectionHeading(heading.title, count: heading.count).fixedSize()
                AppSectionHeading(heading.title, count: heading.count, countBelow: true).fixedSize()
            }
            actions
        }
    } else if let heading {
        AppSectionHeading(heading.title, count: heading.count).fixedSize()
    } else {
        actions
    }
}

/// Keep a single instance of the actions (including the sort sheet) as the count changes.
/// Offer the heading the space left by the ideal chips. Keep spare space between the two groups.
private struct LibraryHeadingLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let heading = subviews.first, let actions = subviews.last else { return .zero }
        let chips = actions.sizeThatFits(.unspecified)
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let title = heading.sizeThatFits(headingProposal(width: width, chips: chips.width))
        let ideal = title.width + AppLayout.controlInset + chips.width
        return CGSize(width: width ?? ideal, height: max(title.height, chips.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let heading = subviews.first, let actions = subviews.last else { return }
        let ideal = actions.sizeThatFits(.unspecified).width
        let offer = headingProposal(width: bounds.width, chips: ideal)
        let remaining = bounds.width - heading.sizeThatFits(offer).width - AppLayout.controlInset
        heading.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: offer)
        // A wider scroll viewport relies on platform-specific alignment of undersized content.
        // Put the viewport itself next to Sort and shrink it only when the chip doesn't fit.
        actions.place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
                      proposal: ProposedViewSize(width: min(ideal, max(0, remaining)), height: nil))
    }

    private func headingProposal(width: CGFloat?, chips: CGFloat) -> ProposedViewSize {
        ProposedViewSize(width: width.map { max(0, $0 - AppLayout.controlInset - chips) }, height: nil)
    }
}

/// Only the Filters viewport yields width. The sort selector keeps its full label.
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
        LibraryFilterChips(state: state, browse: browse)
            .onChange(of: state.revision, initial: true) { _, _ in synchronize() }
            .onChange(of: state.paging?.revision ?? 0) { _, _ in synchronize() }
            .onChange(of: browse.saved.expanded, initial: true) { _, open in state.sortSheetOpen = open }
            .onAppear { state.activeSort = browse }
            .onDisappear {
                if state.activeSort === browse {
                    state.activeSort = nil
                    state.sortSheetOpen = false
                }
            }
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

struct LibraryFilterChips: View {
    @Environment(\.loopColors) private var colors
    let state: LibraryScreenState
    let browse: LibraryBrowseControlsState

    var body: some View {
        HStack(spacing: .zero) {
            ScrollView(.horizontal) {
                LibraryFiltersChip(appliedCount: state.appliedFilterCount, enabled: state.filtersEnabled) { state.openFilters(nil) }
                    .fixedSize(horizontal: true, vertical: false)
            }
            .scrollIndicators(.never)
            Rectangle().fill(colors.hair).frame(width: AppLayout.hairline, height: AppLayout.smallIcon)
                .frame(width: AppLayout.headingGap)
            LibraryBrowseOptionsSelector(state: browse).fixedSize(horizontal: true, vertical: false)
                .environment(\.loopScaleJacket, state.renderedItems.first.map { item in
                    AnyView(ResolvedLibraryCover(item: item, coverImageUrlProvider: state.coverURL,
                                                 imageVariant: .ShelfRow, showReadBadge: false))
                })
        }.environment(\.joinedChips, true)
            .background(colors.raised, in: Capsule())
    }
}
