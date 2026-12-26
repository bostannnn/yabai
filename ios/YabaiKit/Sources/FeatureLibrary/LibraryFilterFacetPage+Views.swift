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
            LibraryFacetButtons(options: state.lengths, state: state)
            LibraryPagesFilterSection(state: state.pagesState, shownCount: state.shownCount)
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
                } else {
                    let data = libraryFacetPageData(panel: page, state: state.filters, facets: state.facets,
                        libraryTitlesById: state.libraryTitlesById, query: state.saved.facetQuery)
                    if data.groups.isEmpty {
                        ScrollView { noMatches }.appSheetScrollContent()
                    } else {
                        LibraryFacetList(state: state, covers: covers, panel: page, groups: data.groups,
                            letters: data.letters, lettered: state.valueCount(page) > AppLetterStripDefaults.minimumCount,
                            searching: !blank)
                    }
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
    enum Target: Hashable {
        case top, heading(String), value([UInt16], selected: Bool)
    }
    struct Row: Identifiable {
        let id: Target
        let group: String
        let value: LibraryFacetPageValue?
    }
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    let panel: LibraryFilterPanel
    let letters: [String]
    let lettered: Bool
    let rail: Bool
    let rows: [Row]
    let starts: ModelStringMap<Int>
    @State private var first: Target? = .top

    init(state: LibraryFilterSheetState, covers: LibraryFilterCovers?, panel: LibraryFilterPanel,
         groups: [LibraryFacetPageGroup], letters: [String], lettered: Bool, searching: Bool) {
        self.state = state
        self.covers = covers
        self.panel = panel
        self.letters = letters
        self.lettered = lettered
        rail = lettered && !searching
        starts = libraryFacetLetterStarts(groups)
        var items = [Row(id: .top, group: "", value: nil)]
        for group in groups {
            items.append(Row(id: .heading(group.title), group: group.title, value: nil))
            for value in group.values {
                items.append(Row(id: .value(textKey(value.value), selected: value.selected), group: group.title, value: value))
            }
        }
        rows = items
    }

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
                let active = rows.first { $0.id == first }?.group
                AlphabetNavigationRail(sections: letters, activeSection: active) { letter in
                    if let index = starts[letter], rows.indices.contains(index) { first = rows[index].id }
                    else { first = .top }
                }.padding(.vertical, AppLayout.headingGap)
            }
        }
    }

    var facetRows: some View {
        ForEach(rows) { row in
            if let value = row.value {
                LibraryFilterValueRow(state: state, covers: covers, panel: panel, value: value, rail: rail)
            } else if row.id == .top {
                Spacer().frame(height: AppLayout.headingGap)
            } else if lettered || row.group == SelectedGroupTitle {
                AppSheetLabel(row.group)
            }
        }
    }
}
