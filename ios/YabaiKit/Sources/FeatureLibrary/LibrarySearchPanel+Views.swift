import SwiftUI
import YabaiUI

/// Content for line 46's search tab; no route or tab bar is created here.
public struct LibrarySearchPanel: View {
    let state: LibrarySearchPanelState
    public init(state: LibrarySearchPanelState) { self.state = state }
    public var body: some View {
        AppSearchPanel(query: Binding(get: { state.query }, set: state.setQuery), placeholder: state.model.placeholder,
                       onDismissRequest: state.finishClosing, state: state.presentation, autoFocus: state.focusRequested,
                       queryContentDescription: "Library search query", fieldIdentifier: LibraryBrowseTopBarSearchFieldTag,
                       scrollReset: state.scrollReset, onCancel: { state.leave(.Cancel) }, onSearch: state.submit) {
            LibrarySearchPanelResults(state: state)
        }.task { state.requestFocus() }
            .task(id: state.revision) { try? await state.resolveSuggestions() }
    }
}
/// Separate content also makes the actual result rows renderable without a native scroll view.
public struct LibrarySearchPanelResults: View {
    let state: LibrarySearchPanelState
    public init(state: LibrarySearchPanelState) { self.state = state }
    public var body: some View {
        let displayed = state.query
        VStack(alignment: .leading, spacing: .zero) {
            ForEach(state.sections, id: \.self) { section in
                switch section {
                case .hint, .noMatches:
                    Text(state.note).appTextStyle(DesignTokens.Typography.bodyMedium).padding(AppLayout.inset)
                case .tags:
                    LibrarySearchTagStrip(suggestions: state.suggestions) { state.choose(.FilterByTag($0), forQuery: displayed) }
                        .padding(.horizontal, AppLayout.inset).padding(.top, AppLayout.headingGap)
                case .books:
                    AppSheetLabel("Books", value: appCount(Int32(clamping: state.model.results.count)))
                    ForEach(Array(state.shown.enumerated()), id: \.offset) { index, item in
                        LibrarySearchResultRow(item: item, query: state.query, progress: state.progress[item.id],
                                               isDownloaded: state.localIDs.contains(item.id), highlighted: index == 0, sorting: state.sorting,
                                               coverImageUrlProvider: state.coverURL) { state.choose(.Open(item), forQuery: displayed) }.padding(.horizontal, AppSearchPanelDefaults.rowMargin)
                    }
                case .showAll:
                    AppSheetDivider()
                    AppSettingsRow(state.showAllLabel, onClick: { state.choose(.ShowAll, forQuery: displayed) }, sheetValue: true)
                }
            }
        }
    }
}
