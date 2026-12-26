import CoreModel
import SwiftUI
import YabaiUI

struct LibrarySavedListSummary: View {
    let state: LibraryFilterSheetState
    @Binding var name: String
    let edit: () -> Void
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let rules = appliedLibraryFilters(state: state.filters, panels: state.panels,
                                          libraryTitlesById: state.libraryTitlesById)
        let groups = Dictionary(grouping: rules, by: \.panel)
        VStack(alignment: .leading, spacing: .zero) {
            LoopNameField("List name", value: $name, readingTitle: true)
                .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
            AppSettingsRow("Change filters", supporting: state.subtitle, onClick: edit)
            ForEach(Array(ModelOrderedSet(rules.map(\.panel))), id: \.self) { panel in
                AppSheetDivider()
                let layout = size.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.headingGap))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppLayout.gridGap))
                layout {
                    Text(panel.sectionLabel).loopText(LoopControlType.label).foregroundStyle(colors.muted)
                    Text((groups[panel] ?? []).map(\.label).joined(separator: ", "))
                        .loopText(LoopType.action).multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.gridGap)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
