import CoreModel
import SwiftUI
import YabaiUI

/// Edit the same library-filter draft without committing when navigating between levels.
struct LibrarySavedListSummary: View {
    let state: LibraryFilterSheetState
    @Binding var name: String
    let edit: () -> Void
    let discard: () -> Void
    @Environment(\.loopColors) private var colors

    var body: some View {
        let rules = appliedLibraryFilters(
            state: state.filters, panels: state.panels, libraryTitlesById: state.libraryTitlesById)
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            LoopNameField("List name", value: $name).padding(.horizontal, AppLayout.inset)
            AppSettingsRow("Change filters", supporting: state.subtitle, onClick: edit)
            VStack(alignment: .leading, spacing: AppLayout.gridGap) {
                ForEach(Array(rules.enumerated()), id: \.offset) { _, rule in
                    AppDivider()
                    HStack(alignment: .firstTextBaseline, spacing: AppLayout.inset) {
                        Text(rule.panel.label).loopText(LoopType.caption).foregroundStyle(colors.muted)
                        Text(rule.label).loopText(LoopType.action)
                    }
                }
                AppDivider()
                AppTextButton("Discard", contentColor: colors.action, action: discard)
            }.padding(.horizontal, AppLayout.inset)
        }
    }
}
