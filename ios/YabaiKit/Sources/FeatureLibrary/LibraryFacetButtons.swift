import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFacetButtons: View {
    let options: [LibraryFilterChipOption]
    let state: LibraryFilterSheetState
    var body: some View {
        AppFlowRow(horizontal: LoopFacetDefaults.gap, vertical: .zero) {
            ForEach(options, id: \.literalID) { option in
                LoopFacetButton(option.label, selected: option.selected, count: option.count, enabled: option.available) {
                    state.apply(option.toggled)
                }
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}

struct LibraryGenreGrid: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    let options: [LibraryFilterChipOption]
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap),
                                 count: LoopJacketDefaults.columns(textSize)), spacing: .zero) {
            ForEach(options, id: \.literalID) { option in
                LoopJacketChoice(option.label, selected: option.selected, count: option.count,
                                 enabled: option.available, onToggle: { state.apply(option.toggled) }) {
                    if let covers {
                        LibraryValueJackets(covers: covers, panel: .Genre, value: option.label,
                                            grid: true, picked: option.selected)
                    }
                }
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}

private extension LibraryFilterChipOption {
    var literalID: [UInt16] { textKey(key) }
}
