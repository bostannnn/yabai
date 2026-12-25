import SwiftUI
import YabaiUI

/// Content for line 46's search tab; no route or tab bar is created here.
public struct LibrarySearchPanel: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    #if os(iOS)
    @Environment(\.verticalSizeClass) private var heightClass
    #endif
    private var inlineAction: Bool {
        #if os(iOS)
        heightClass == .compact || typeSize.isAccessibilitySize
        #else
        true
        #endif
    }
    let state: LibrarySearchPanelState
    public init(state: LibrarySearchPanelState) { self.state = state }
    public var body: some View {
        AppSearchPanel(query: Binding(get: { state.query }, set: state.setQuery), placeholder: state.model.placeholder,
                       onDismissRequest: state.finishClosing, state: state.presentation, autoFocus: state.focusRequested,
                       queryContentDescription: "Library search query", fieldIdentifier: LibraryBrowseTopBarSearchFieldTag,
                       scrollReset: state.scrollReset, onCancel: { state.leave(.Cancel) }, onSearch: state.submit) {
            LibrarySearchPanelResults(state: state, inlineAction: inlineAction)
        }.safeAreaInset(edge: .bottom, spacing: .zero) {
            if !inlineAction && state.sections.contains(.showAll) {
                SearchAllAction(state: state, displayed: state.resultsQuery)
            }
        }.task { state.requestFocus() }
            .task(id: state.revision) { try? await state.resolveSuggestions() }
    }
}
private struct SearchAllAction: View {
    @Environment(\.loopColors) private var loop
    let state: LibrarySearchPanelState
    let displayed: String
    var body: some View {
        VStack(spacing: .zero) {
            AppSheetDivider()
            LoopPrimaryAction(state.showAllLabel, icon: .GridView) { state.choose(.ShowAll, forQuery: displayed) }
                .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
        }.background(loop.background)
    }
}

/// Separate content also makes the actual result rows renderable without a native scroll view.
public struct LibrarySearchPanelResults: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: LibrarySearchPanelState
    let inlineAction: Bool
    public init(state: LibrarySearchPanelState, inlineAction: Bool = true) {
        self.state = state
        self.inlineAction = inlineAction
    }
    public var body: some View {
        let displayed = state.resultsQuery
        VStack(alignment: .leading, spacing: .zero) {
            ForEach(state.sections, id: \.self) { section in
                switch section {
                case .hint:
                    Text(state.note).appTextStyle(DesignTokens.Typography.bodyMedium).padding(AppLayout.inset)
                case .noMatches:
                    AppSheetLabel("Books", value: appCount(0))
                    VStack(spacing: AppLayout.headingGap) {
                        Text("No matches").loopText(LoopType.section).accessibilityAddTraits(.isHeader)
                        Text("Try part of a title or a name.").appTextStyle(DesignTokens.Typography.bodyMedium)
                        LoopPrimaryAction("Clear search", icon: .Close) { state.clearNoMatches(forQuery: displayed) }
                    }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(AppLayout.inset)
                case .tags:
                    LibrarySearchTagStrip(suggestions: state.suggestions) { state.choose(.FilterByTag($0), forQuery: displayed) }
                        .padding(.horizontal, AppLayout.inset).padding(.top, AppLayout.headingGap)
                case .books:
                    if state.displayingSearch { AppSheetLabel("Books", value: appCount(Int32(clamping: state.model.results.count))) }
                    else { AppSheetLabel("Recently read") }
                    if state.picks == nil && !state.displayingSearch && !typeSize.isAccessibilitySize {
                        recentCovers(displayed: displayed)
                    } else {
                        ForEach(Array(state.shown.enumerated()), id: \.offset) { _, item in
                            LibrarySearchResultRow(item: item, query: displayed, progress: state.progress[item.id],
                                                   isDownloaded: state.localIDs.contains(item.id), sorting: state.sorting, picked: state.picks?.contains(item.id),
                                                   coverImageUrlProvider: state.coverURL) { state.choose(.Open(item), forQuery: displayed) }.padding(.horizontal, AppSearchPanelDefaults.rowMargin)
                        }
                    }
                case .showAll:
                    if inlineAction { SearchAllAction(state: state, displayed: displayed) }
                }
            }
        }
    }

    private func recentCovers(displayed: String) -> some View {
        let books = state.shown
        let columns = 3
        return VStack(spacing: AppLayout.gridGap) {
            ForEach(Array(stride(from: 0, to: books.count, by: columns)), id: \.self) { start in
                HStack(alignment: .top, spacing: AppLayout.headingGap) {
                    ForEach(0..<columns, id: \.self) { column in
                        if start + column < books.count {
                            let book = books[start + column]
                            let progress = state.progress[book.id]
                            LibraryCoverActionCard(
                                item: book, title: itemPrimaryText(item: book), coverImageUrlProvider: state.coverURL,
                                isDownloaded: state.localIDs.contains(book.id), isRead: progress?.isComplete == true,
                                supportingText: itemSecondaryText(item: book), trailingText: progress?.label, trailingLines: 2
                            ) { state.choose(.Open(book), forQuery: displayed) }
                            .frame(minWidth: .zero, maxWidth: .infinity)
                        } else {
                            Spacer(minLength: .zero).frame(minWidth: .zero, maxWidth: .infinity)
                        }
                    }
                }
            }
        }.padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
    }
}
