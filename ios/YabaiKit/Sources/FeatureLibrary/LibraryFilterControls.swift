import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFilterOverview: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var size
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    var headingView: LibraryView = .All

    var choices: [LibraryAppliedFilter] {
        appliedLibraryFilters(state: state.filters, panels: state.panels, libraryTitlesById: state.libraryTitlesById)
            .filter { $0.panel != headingView.filterPanel }
    }

    var search: some View {
        AppSearchField(query: Binding(get: { state.saved.findQuery }, set: state.setFindQuery),
                       placeholder: size >= .xxxLarge ? "Search filters" : "Genre, author, place or tag",
                       contentDescription: "Search filters by genre, author, place or tag")
            .padding(.horizontal, AppLayout.inset)
    }

    @ViewBuilder var picked: some View {
        let values = choices
        if !values.isEmpty {
            HStack(spacing: .zero) {
                ScrollView(.horizontal) {
                    HStack(spacing: AppLayout.headingGap) {
                        ForEach(Array(values.enumerated()), id: \.offset) { _, choice in
                            AppRemovableChip(choice.label, onClick: {
                                if choice.panel.opensAsPage || choice.panel == .Pages { state.push(choice.panel) }
                                else { state.setFindQuery(""); state.open(at: choice.panel) }
                            }, onRemove: { state.apply(choice.without) })
                        }
                    }
                }.scrollIndicators(.hidden)
                AppTextButton("Clear all", contentColor: colors.action, action: state.clearAll)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.leading, AppLayout.inset).padding(.trailing, AppLayout.headingGap)
        }
    }

    var body: some View {
        VStack(spacing: AppLayout.headingGap) {
            search
            picked
            ScrollView {
                LazyVStack(alignment: .leading, spacing: .zero) { sections }.scrollTargetLayout()
                    .padding(.bottom, AppLayout.headingGap)
            }
            .appSheetScrollContent()
            .scrollPosition(id: Binding(get: { state.saved.overviewSection }, set: { id in
                if state.page == nil, let id { state.saved.overviewSection = id }
            }), anchor: .top)
        }
    }

    @ViewBuilder var sections: some View {
        if !trimmed(state.saved.findQuery).isEmpty {
            LibraryFilterFindResults(state: state, covers: covers)
        } else {
            let available = state.withChoice
            ForEach(state.sections, id: \.rawValue) { panel in
                LibraryFilterOverviewSection(panel: panel, state: state, covers: covers, hasChoice: available.contains(panel))
            }
        }
    }
}
