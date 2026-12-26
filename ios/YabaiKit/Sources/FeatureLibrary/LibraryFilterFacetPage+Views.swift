import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryFilterFacetPage: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?

    public init(state: LibraryFilterSheetState, covers: LibraryFilterCovers? = nil) {
        self.state = state
        self.covers = covers
    }

    var search: some View {
        AppSearchField(query: Binding(get: { state.saved.facetQuery }, set: state.setFacetQuery),
                       placeholder: state.facetSearchPlaceholder).padding(.horizontal, AppLayout.inset)
    }

    var length: some View {
        VStack(spacing: AppLayout.gridGap) {
            LibraryFacetButtons(options: state.lengths, state: state, balanced: true)
            LibraryPagesFilterSection(state: state.pagesState, shownCount: state.pagesState.typing ? nil : state.shownCount)
        }.padding(.top, AppLayout.headingGap)
    }

    public var body: some View {
        if state.page == .Pages {
            ScrollViewReader { proxy in
                ScrollView { length }
                    .appSheetScrollContent()
                    .scrollDismissesKeyboard(.interactively)
                    .onScrollGeometryChange(for: CGFloat.self) { $0.containerSize.height } action: { _, _ in
                        if state.pagesState.fromFocused { proxy.scrollTo(false, anchor: .center) }
                        if state.pagesState.toFocused { proxy.scrollTo(true, anchor: .center) }
                    }
            }
        } else if let page = state.page {
            VStack(spacing: .zero) {
                search
                let blank = trimmed(state.saved.facetQuery).isEmpty
                if blank && (page == .SetIn || page == .When) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: .zero) {
                            if state.valueCount(page) == 0 { noMatches }
                            else if page == .SetIn { places }
                            else { timeline }
                        }.padding(.vertical, AppLayout.headingGap)
                    }.appSheetScrollContent()
                } else if let result = state.prepared, result.request.page == page,
                          result.request.query == state.facetRequest.query, let data = result.rows {
                    if data.rows.count == 1 {
                        ScrollView { noMatches }.appSheetScrollContent()
                    } else {
                        LibraryFacetList(state: state, covers: covers, panel: page, data: data, searching: !blank)
                            .disabled(result.request != state.facetRequest)
                    }
                } else {
                    Spacer()
                }
            }
        }
    }

    private var noMatches: some View {
        LibraryFilterNoMatches(message: "Try part of a name.") { state.setFacetQuery("") }
    }

    private var places: some View {
        let rows = state.places(limit: .max)
        let biggest = rows.compactMap(\.count).max() ?? 0
        return ForEach(rows, id: \.literalID) { row in
            AppCheckRow(row.value, checked: row.selected, supporting: row.count.map(bookCountLabel),
                        share: biggest > 0 ? Double(row.count ?? 0) / Double(biggest) : nil, indent: row.city,
                        enabled: row.selected || row.count != 0, onLongClick: state.tagSortAction(.SetIn, value: row.value)) {
                state.toggle(.SetIn, value: row.value)
            }.padding(.horizontal, AppLayout.inset)
        }
    }

    private var timeline: some View {
        AppTimeline(entries: state.timeline,
                    onLongClick: { state.openTagSort(.When, value: $0.key) },
                    isLongClickEnabled: { state.tagSortAction(.When, value: $0.key) != nil },
                    onToggle: { state.toggle(.When, value: $0.key) })
            .padding(.horizontal, AppLayout.inset)
    }
}

private extension LibraryFilterPlaceRow {
    var literalID: [UInt16] { textKey(value) }
}

/// The scroll target is the item, never its position in the changing list.
/// A value moving between groups cannot drag the viewport to its new group.
struct LibraryFacetList: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    let panel: LibraryFilterPanel
    let data: LibraryFacetRows
    let searching: Bool
    var rail: Bool { data.lettered && !searching }
    @State private var first: LibraryFacetRows.Target? = .top

    var body: some View {
        HStack(spacing: .zero) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: .zero) {
                    facetRows
                }.scrollTargetLayout().padding(.bottom, AppLayout.headingGap)
            }
            .appSheetScrollContent().scrollPosition(id: $first, anchor: .top)
            .onChange(of: state.saved.facetQuery) { _, _ in first = .top }
            if rail {
                let active = first.flatMap { data.groupByID[$0] }
                AlphabetNavigationRail(sections: data.letters, activeSection: active) { letter in
                    if let index = data.starts[letter], data.rows.indices.contains(index) { first = data.rows[index].id }
                    else { first = .top }
                }.padding(.vertical, AppLayout.headingGap)
            }
        }
    }

    var facetRows: some View {
        ForEach(data.rows) { row in
            if let value = row.value {
                LibraryFilterValueRow(state: state, covers: covers, panel: panel, value: value, rail: rail)
            } else if row.id == .top {
                Spacer().frame(height: AppLayout.headingGap)
            } else if data.lettered || row.group == SelectedGroupTitle {
                AppSheetLabel(row.group)
            }
        }
    }
}
