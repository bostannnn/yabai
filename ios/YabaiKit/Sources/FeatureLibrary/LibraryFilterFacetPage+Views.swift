import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryFilterFacetPage: View {
    let state: LibraryFilterSheetState
    public init(state: LibraryFilterSheetState) { self.state = state }
    public var body: some View {
        if state.page == .Pages {
            ScrollView { LibraryPagesFilterSection(state: state.pagesState) }
        } else {
            VStack(spacing: AppLayout.headingGap) {
                AppSearchField(query: Binding(get: { state.saved.facetQuery }, set: state.setFacetQuery), placeholder: state.facetSearchPlaceholder)
                    .padding(.horizontal, AppLayout.inset)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: .zero) {
                            Rectangle().opacity(0).frame(height: AppLayout.smallGap).id(0)
                            facetRows
                        }
                    }.task(id: state.navigationRevision) {
                        if let index = state.letterScrollIndex { proxy.scrollTo(index, anchor: .top) }
                    }
                }
            }
        }
    }
    @ViewBuilder var facetRows: some View {
        if trimmed(state.saved.facetQuery).isEmpty && state.page == .SetIn {
            LibraryFilterPlacesChecksSection(state: state, limit: Int(Int32.max), showLabel: false)
        } else if trimmed(state.saved.facetQuery).isEmpty && state.page == .When {
            LibraryFilterTimelineSection(state: state, showLabel: false)
        } else if state.facetGroups.isEmpty {
            Text("No matches").appTextStyle(DesignTokens.Typography.bodyMedium).padding(AppLayout.inset)
        } else {
            ForEach(Array(state.facetGroups.enumerated()), id: \.offset) { _, group in
                AppSheetLabel(group.title).id(libraryFacetPageLetterIndex(state.facetGroups, group.title) ?? 0)
                ForEach(Array(group.values.enumerated()), id: \.offset) { _, value in
                    AppFacetValueRow(value.label, count: value.count, checked: value.selected, onLongClick: state.page.flatMap { state.tagSortAction($0, value: value.value) }) {
                        if let panel = state.page { state.toggle(panel, value: value.value) }
                    }
                    AppSheetDivider()
                }
            }
        }
    }
}
