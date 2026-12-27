import CoreModel
import Foundation
import SwiftUI
import YabaiUI

/// Slot adapter: the host still owns coherent catalog/filter recomputes and persistence.
package struct LibraryFilterSheetHost: View {
    private let docked: Bool
    private var dialog: AnyView?
    @Environment(\.libraryTagSorting) private var tagSorting
    let screen: LibraryScreenState
    let owner: LibraryFilterSheetState
    @State private var presenter = UUID()
    private var tagged: LibraryFilterFacetsState { owner.tagged }

    package init(screen: LibraryScreenState, dialog: AnyView? = nil, docked: Bool = false) {
        self.docked = docked
        self.dialog = dialog
        self.screen = screen
        owner = screen.filterSession
    }
    package var body: some View {
        LibraryFilterSheet(state: owner, covers: screen.filterCovers, dialog: dialog, docked: docked,
                           headingView: screen.gridHeading()?.view ?? .All, presenter: presenter)
            .onAppear { owner.presenter = presenter }
            .onLatest(of: screen.revision) { _, _ in synchronize() }
            .task(latest: FacetTaskKey(revision: screen.revision, sorting: tagSorting.sortingFor(source: screen.input.source))) {
                let context = screen.effectiveContext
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
