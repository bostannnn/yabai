import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFilterOverviewSection: View {
    @Environment(\.loopColors) private var colors
    let panel: LibraryFilterPanel
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    let hasChoice: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if !panel.opensInPlace {
                AppSheetDivider()
                facetRow
            } else if hasChoice {
                openSection.padding(.bottom, AppLayout.headingGap)
            } else {
                AppSheetLabel(panel.label)
                Text("None with these filters").loopText(LoopType.body)
                    .foregroundStyle(colors.muted).padding(.horizontal, AppLayout.inset)
                AppSheetSectionEnd()
            }
        }
    }

    private var facetRow: some View {
        let picks = libraryFilterRowPicks(panel: panel, state: state.filters, libraryTitlesById: state.libraryTitlesById)
        let count = panel == .Pages ? 0 : state.prepared?.counts[panel]
        let value = hasChoice ? (picks ?? count.map { $0 > 0 ? appCount(Int32(clamping: $0)) : "Any" } ?? "") : "None"
        return AppSettingsRow(panel.sectionLabel, onClick: { state.push(panel) }, enabled: hasChoice,
                              buttonLabel: panel.sectionLabel, sheetValue: true, trailing: {
            Text(value).loopText(picks == nil ? LoopControlType.hint : LoopControlType.minor)
                .monospacedDigit().foregroundStyle(picks == nil ? colors.muted : colors.action)
                .multilineTextAlignment(.trailing).lineLimit(1)
        }).accessibilityValue(value)
    }

    @ViewBuilder private var openSection: some View {
        let options = state.options(panel)
        if panel == .ReadingStatus {
            LoopCountBands(options: options.map {
                LoopCountOption(label: $0.label, count: $0.count, selected: $0.selected)
            }) { index in
                if options.indices.contains(index) { state.apply(options[index].toggled) }
            }
            .padding(.horizontal, AppLayout.inset - AppLayout.headingGap)
            .padding(.top, AppLayout.headingGap)
        } else {
            let count = state.valueCount(panel)
            AppSheetLabel(panel.label, more: panel.opensAsPage && count > options.count
                          ? "All " + appCount(Int32(clamping: count)) : nil, onMore: { state.push(panel) })
            if panel == .Genre {
                LibraryGenreGrid(state: state, covers: covers, options: options)
            } else {
                LibraryFacetButtons(options: options, state: state)
            }
        }
    }
}
