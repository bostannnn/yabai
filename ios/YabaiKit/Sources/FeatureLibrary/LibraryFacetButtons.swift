import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFacetButtons: View {
    let options: [LibraryFilterChipOption]
    let state: LibraryFilterSheetState
    var body: some View {
        AppFlowRow(horizontal: LoopFacetDefaults.gap, vertical: .zero) {
            ForEach(options, id: \.key) { option in
                LoopFacetButton(option.label, selected: option.selected, count: option.count, enabled: option.available) {
                    state.apply(option.toggled)
                }
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}

struct LibraryGenreGrid: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let options = state.options(.Genre, limit: LibraryFilterPanel.Genre.topChipLimit)
        let count = state.valueCount(.Genre)
        AppSheetLabel(LibraryFilterPanel.Genre.label,
                      more: count > options.count ? "All " + appCount(Int32(clamping: count)) : nil,
                      onMore: { state.push(.Genre) })
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap),
                                 count: LoopJacketDefaults.columns(textSize)), spacing: .zero) {
            ForEach(options, id: \.key) { option in
                LoopJacketChoice(option.label, selected: option.selected, count: option.count,
                                 enabled: option.available, onToggle: { state.apply(option.toggled) }) {
                    if let covers {
                        let book = covers.genreCover(option.label)
                        LoopJackets(count: book == nil ? 0 : 1, width: LoopJacketDefaults.grid,
                                    slots: 2, picked: option.selected) { _ in
                            if let book {
                                ResolvedLibraryCover(item: book, coverImageUrlProvider: covers.coverImageUrlProvider,
                                                     imageVariant: .ShelfRow, showReadBadge: false)
                            }
                        }
                    }
                }
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}
