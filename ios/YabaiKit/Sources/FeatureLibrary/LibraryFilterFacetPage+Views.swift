import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryFilterFacetPage: View {
    let state: LibraryFilterSheetState
    @Environment(\.loopColors) private var colors
    let covers: LibraryFilterSeriesCovers?
    public init(state: LibraryFilterSheetState, covers: LibraryFilterSeriesCovers? = nil) {
        self.state = state
        self.covers = covers
    }
    private var search: some View {
        AppSearchField(query: Binding(get: { state.saved.facetQuery }, set: state.setFacetQuery),
                       placeholder: state.facetSearchPlaceholder).padding(.horizontal, AppLayout.inset)
    }
    var shortList: some View {
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            search
            facetRows
        }
    }
    public var body: some View {
        if state.page == .Pages {
            ScrollView {
                LibraryPagesFilterSection(state: state.pagesState).padding(.top, AppLayout.headingGap)
                Text(state.shownCount == 1 ? "1 book" : "\(state.shownCount) books")
                    .loopText(LoopType.caption).foregroundStyle(colors.action)
            }.appSheetScrollContent()
        } else {
            VStack(spacing: AppLayout.headingGap) {
                search
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: .zero) {
                            Rectangle().opacity(0).frame(height: AppLayout.smallGap).id(0)
                            facetRows
                        }
                    }.appSheetScrollContent().task(id: state.navigationRevision) {
                        if let index = state.letterScrollIndex { proxy.scrollTo(index, anchor: .top) }
                    }
                }
            }
        }
    }
    @ViewBuilder var facetRows: some View {
        if state.facetGroups.isEmpty {
            Text("No matches").loopText(LoopType.body).padding(AppLayout.inset)
        } else if let panel = state.page {
            ForEach(Array(state.facetGroups.enumerated()), id: \.offset) { _, group in
                if group.title == "Selected" || state.valueCount(panel) > 20 {
                    AppSheetLabel(group.title).id(libraryFacetPageLetterIndex(state.facetGroups, group.title) ?? 0)
                }
                ForEach(group.values, id: \.value) { value in
                    HStack(spacing: .zero) {
                        if let covers, let book = jacket(panel, value.label, covers) {
                            ResolvedLibraryCover(item: book, coverImageUrlProvider: covers.coverImageUrlProvider,
                                                 imageVariant: .ShelfRow, showReadBadge: false)
                                .frame(width: AppLayout.icon, height: AppLayout.chipHeight)
                                .padding(.leading, AppLayout.inset).accessibilityHidden(true)
                        }
                        AppFacetValueRow(value.label, count: value.count, checked: value.selected,
                                         onLongClick: state.tagSortAction(panel, value: value.value)) {
                            state.toggle(panel, value: value.value)
                        }.accessibilityLabel(spokenLabel(value))
                    }
                }
            }
        }
    }

    private func spokenLabel(_ value: LibraryFacetPageValue) -> String {
        guard let count = value.count else { return value.label }
        return value.label + (count == 1 ? ", 1 book" : ", \(count) books")
    }

    private func jacket(_ panel: LibraryFilterPanel, _ label: String, _ covers: LibraryFilterSeriesCovers) -> ReadableItem? {
        switch panel {
        case .Genre: covers.genreCover(label)
        case .Series: covers.booksOf(label).first
        case .SetIn, .When, .Tag: covers.tagCover(label)
        default: nil
        }
    }
}
