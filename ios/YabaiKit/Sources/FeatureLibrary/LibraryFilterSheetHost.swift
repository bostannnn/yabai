import CoreModel
import SwiftUI

/// Slot adapter: the host still owns coherent catalog/filter recomputes and persistence.
package struct LibraryFilterSheetHost: View {
    private let docked: Bool
    private var dialog: AnyView?
    @Environment(\.libraryTagSorting) private var tagSorting
    let screen: LibraryScreenState
    @State private var owner: LibraryFilterSheetState
    @State private var covers: LibraryFilterSeriesCovers?
    @State private var tagged = LibraryFilterFacetsState()
    package init(screen: LibraryScreenState, dialog: AnyView? = nil, docked: Bool = false) {
        self.docked = docked
        self.dialog = dialog
        self.screen = screen
        let input = screen.input
        _owner = State(initialValue: LibraryFilterSheetState(panels: input.filterPanels, filters: input.filters, facets: input.filterFacets,
            libraryTitlesById: input.libraryTitlesById, shownCount: screen.filterShownCount, totalCount: input.totalItemCount,
            source: input.source, initialPanel: screen.saved.openFilterPanel.flatMap(LibraryFilterPanel.init(rawValue:)),
            listMode: input.filterListMode, onFilterStateChanged: { screen.callbacks.onFilterStateChanged($0) }, onClearFilters: { screen.callbacks.onClearFilters() },
            onDismiss: screen.dismissFilters, onSaveAsList: screen.callbacks.onSaveFiltersAsList.map { callback in { callback(screen.input.filters) } }))
    }
    package var body: some View {
        LibraryFilterSheet(state: owner, seriesCovers: covers, dialog: dialog, docked: docked,
                           headingView: screen.gridHeading()?.view ?? .All)
            .onChange(of: screen.revision) { _, _ in synchronize() }
            .onChange(of: screen.saved.openFilterPanel) { _, name in owner.open(at: name.flatMap(LibraryFilterPanel.init(rawValue:))) }
            .onChange(of: screen.input.filterPanelRequest) { _, request in
                owner.open(at: screen.saved.openFilterPanel.flatMap(LibraryFilterPanel.init(rawValue:)), request: request)
            }
            .task(id: FacetTaskKey(revision: screen.revision, sorting: tagSorting.sortingFor(source: screen.input.source))) {
                let context = screen.effectiveContext
                covers = screen.input.filterPool.isEmpty ? nil : .init(pool: screen.input.filterPool, progressByItemId: context.progressByItemId, coverImageUrlProvider: screen.coverURL)
                do {
                    try await tagged.resolve(pool: screen.input.filterPool, filters: screen.input.filters,
                                             sorting: tagSorting.sortingFor(source: screen.input.source), statuses: screen.input.readingStatusByItemId,
                                             pages: screen.input.pageCounts, localIDs: context.locallyAvailableItemIds)
                    synchronize()
                } catch { /* The cancelled view's stale computation must not publish. */ }
            }
    }
    private func synchronize() {
        let input = screen.input
        owner.listMode = input.filterListMode
        owner.update(panels: input.filterPanels, filters: input.filters, facets: tagged.value.map { input.filterFacets.withTagFacets($0) } ?? input.filterFacets,
                     libraryTitlesById: input.libraryTitlesById, shownCount: screen.filterShownCount, totalCount: input.totalItemCount)
    }
}
private struct FacetTaskKey: Hashable { let revision: Int; let sorting: LibraryTagSorting? }
