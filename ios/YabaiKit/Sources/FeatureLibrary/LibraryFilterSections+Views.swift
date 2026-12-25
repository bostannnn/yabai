import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFilterTopChipsSection: View {
    let panel: LibraryFilterPanel
    let state: LibraryFilterSheetState
    var body: some View {
        let options = state.options(panel, limit: panel.topChipLimit)
        AppFlowRow {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                AppChip(option.label, selected: option.selected, count: option.count.map { Int32(clamping: $0) }, onLongClick: state.tagSortAction(panel, value: option.label), onLongClickLabel: "Sort tag") { state.apply(option.toggled) }
            }
        }.padding(.horizontal, AppLayout.inset)
        if state.valueCount(panel) > options.count { LibraryFilterShowAllButton(label: state.allLabel(panel)) { state.push(panel) } }
    }
}
struct LibraryFilterFindResults: View {
    let state: LibraryFilterSheetState
    var body: some View {
        if state.findGroups.isEmpty {
            Text("Nothing in the filters matches.").appTextStyle(DesignTokens.Typography.bodyMedium).padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
        } else {
            ForEach(Array(state.findGroups.enumerated()), id: \.offset) { _, group in
                AppSheetLabel(group.panel.label)
                ForEach(Array(group.matches.enumerated()), id: \.offset) { _, match in
                    AppFacetValueRow(match.label, count: match.count, checked: match.selected, marked: match.matchStart..<match.matchEnd, round: false, onLongClick: state.tagSortAction(match.panel, value: match.value)) {
                        state.toggle(match.panel, value: match.value)
                    }.disabled(!match.selected && match.count == 0).opacity(!match.selected && match.count == 0 ? 0.38 : 1)
                }
            }
        }
    }
}
struct LibraryFilterShowAllButton: View {
    let label: String
    let action: () -> Void
    var body: some View { AppTextButton(label, action: action).padding(.leading, AppLayout.headingGap) }
}
