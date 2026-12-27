import CoreModel
import SwiftUI
import YabaiUI

public struct LibrarySearchPanel: View {
    let state: LibrarySearchPanelState
    public init(state: LibrarySearchPanelState) { self.state = state }

    public var body: some View {
        AppSearchPanel(query: Binding(get: { state.query }, set: state.setQuery), placeholder: state.placeholder, prompt: state.fieldPrompt,
                       onDismissRequest: state.finishClosing, state: state.presentation, autoFocus: state.focusRequested,
                       queryContentDescription: "Library search query", fieldIdentifier: LibraryBrowseTopBarSearchFieldTag,
                       scrollReset: state.scrollReset, onCancel: { state.leave(.Cancel) }, onSearch: state.submit) {
            LibrarySearchPanelResults(state: state, inlineAction: false)
        }.safeAreaInset(edge: .bottom, spacing: .zero) {
            if state.sections.contains(.showAll) {
                SearchAllAction(state: state, displayed: state.resultsQuery)
            }
        }.task { state.requestFocus() }
            .task(latest: state.revision) { try? await state.resolveSuggestions() }
            .task(latest: state.revision) { await state.prepareCovers() }
    }
}

private struct SearchAllAction: View {
    @Environment(\.loopColors) private var loop
    let state: LibrarySearchPanelState
    let displayed: String
    var body: some View {
        VStack(spacing: .zero) {
            AppSheetDivider()
            LoopPrimaryAction(state.showAllLabel, icon: .ArrowForward) { state.choose(.ShowAll, forQuery: displayed) }
                .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.gridGap)
        }.background(loop.background)
    }
}

/// Static snapshots can include the foot. The phone pins it outside the scrolling rows.
public struct LibrarySearchPanelResults: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .body) private var fontScale: CGFloat = 1
    private static let recentRowFontScale: CGFloat = 1.4
    let state: LibrarySearchPanelState
    let inlineAction: Bool
    public init(state: LibrarySearchPanelState, inlineAction: Bool = true) {
        self.state = state
        self.inlineAction = inlineAction
    }

    public var body: some View {
        if inlineAction {
            VStack(alignment: .leading, spacing: .zero) { rows }
        } else {
            LazyVStack(alignment: .leading, spacing: .zero) { rows }
        }
    }

    @ViewBuilder private var rows: some View {
        let displayed = state.resultsQuery
        let sections = state.sections
        if sections.contains(.hint) {
            Text(state.note).loopText(DesignTokens.Typography.bodyMedium)
                .foregroundStyle(colors.muted).padding(AppLayout.inset)
        }
        if sections.contains(.lists) {
            AppSheetLabel("Lists", value: libraryIntegerLabel(state.foundLists.count, locale: .current))
            ForEach(state.foundLists) { list in
                AppListRow(list.name, line: list.line, onClick: { state.openList(list.id, forQuery: displayed) }, highlight: displayed) { list.cover() }
                    .padding(.horizontal, AppSearchPanelDefaults.rowMargin)
            }
        }
        if sections.contains(.tags) {
            let version = state.revision
            AppSheetLabel("Filter by")
            ForEach(state.suggestions.enumerated(), id: \.element.chip) { index, suggestion in
                VStack(spacing: .zero) {
                    if index > 0 { AppSheetDivider() }
                    LibrarySearchTagRow(suggestion: suggestion, covers: state.covers) {
                        state.choose(.FilterByTag(suggestion.chip), forQuery: displayed, suggestionVersion: version)
                    }.padding(.horizontal, AppLayout.inset)
                }
            }
        }
        if sections.contains(.noMatches) {
            LoopEmptyMessage("No matches", body: "Try part of a name or a genre.") {
                LoopPrimaryAction("Clear search", icon: .ArrowForward) { state.clearNoMatches(forQuery: displayed) }
                    .accessibilityIdentifier("search-empty-clear")
            }.frame(maxWidth: .infinity)
                .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.sectionGap)
        }
        if sections.contains(.books) {
            if state.displayingSearch { AppSheetLabel(state.resultsHeading, value: libraryIntegerLabel(state.model.results.count, locale: .current)) }
            else { AppSheetLabel("Recently read") }
            if state.picks == nil && !state.displayingSearch && fontScale < Self.recentRowFontScale && !size.isAccessibilitySize {
                RecentSearchCovers(state: state, displayed: displayed)
            } else {
                ForEach(state.shown.enumerated(), id: \.element.id) { index, item in
                    VStack(spacing: .zero) {
                        if index > 0 { AppSheetDivider() }
                        LibrarySearchResultRow(item: item, query: displayed, preferIssueLabels: state.preferIssueLabels, progress: state.progress[item.id],
                            isDownloaded: state.localIDs.contains(item.id), sorting: state.sorting,
                            picked: state.picks?.contains(item.id), coverImageUrlProvider: state.coverURL,
                            onCoverVisible: state.onCoverVisible) {
                                state.choose(.Open(item), forQuery: displayed)
                            }.padding(.horizontal, AppSearchPanelDefaults.rowMargin)
                    }
                }
            }
        }
        if inlineAction && sections.contains(.showAll) { SearchAllAction(state: state, displayed: displayed) }
    }
}
