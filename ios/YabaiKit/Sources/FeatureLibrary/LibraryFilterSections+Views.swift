import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFilterNoMatches: View {
    let message: String
    let clear: () -> Void
    var body: some View {
        LoopEmptyMessage("No matches", body: message) {
            LoopSecondaryAction("Clear search", action: clear)
                .accessibilityIdentifier("filter-empty-clear")
        }.frame(maxWidth: .infinity)
            .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.sectionGap)
    }
}

/// A separate view keeps jacket lookup, progress and tag actions inside the lazy row.
struct LibraryFilterValueRow: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    let panel: LibraryFilterPanel
    let value: LibraryFacetPageValue
    var found: Range<Int>?
    var rail = false

    private var supporting: String? {
        if found == nil, panel == .Series, let covers {
            return libraryFilterSeriesLine(value.count, covers.readCount(value.label, shown: value.count))
        }
        return value.count.map(bookCountLabel)
    }

    var body: some View {
        AppCheckRow(value.label, checked: value.selected, supporting: supporting,
                    enabled: value.selected || value.count != 0, found: found,
                    onLongClick: state.tagSortAction(panel, value: value.value), jackets: {
            if let covers {
                LibraryValueJackets(covers: covers, panel: panel,
                                    value: panel == .Library ? value.value : value.label)
            }
        }) { state.toggle(panel, value: value.value) }
        .padding(.leading, AppLayout.inset).padding(.trailing, rail ? AppLayout.headingGap : AppLayout.inset)
    }
}

struct LibraryFilterFindResults: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?

    var body: some View {
        let groups = state.prepared?.found ?? []
        if state.prepared?.request != state.facetRequest {
            Spacer()
        } else if groups.isEmpty {
            LibraryFilterNoMatches(message: "Try part of a genre, an author, a place or a tag.") {
                state.setFindQuery("")
            }
        } else {
            ForEach(groups, id: \.panel) { group in
                AppSheetLabel(group.panel.label)
                ForEach(group.matches, id: \.literalID) { match in
                    LibraryFilterValueRow(state: state, covers: covers, panel: group.panel,
                        value: .init(value: match.value, label: match.label, count: match.count, selected: match.selected),
                        found: match.matchStart..<match.matchEnd)
                }
            }
        }
    }
}

private extension LibraryFilterFindMatch {
    var literalID: [UInt16] { textKey(value) }
}
