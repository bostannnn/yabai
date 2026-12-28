import CoreModel
import SwiftUI
import YabaiUI

/// The Library's search, or a series': a sheet over its page, from the button that opened it.
public struct LibrarySearchPanel: View {
    @LibraryFoldFontScale private var fontScale
    let state: LibrarySearchPanelState
    let booksHidden: Bool
    /// `booksHidden`: on a tablet the list already has the whole width, so the sheet starts at the page's edge.
    public init(state: LibrarySearchPanelState, booksHidden: Bool = false) {
        self.state = state
        self.booksHidden = booksHidden
    }

    public var body: some View {
        GeometryReader { proxy in
            let size = CGSize(width: proxy.size.width, height: proxy.size.height + proxy.safeAreaInsets.bottom)
            let pane = LibraryFoldWindow(size: size, status: proxy.safeAreaInsets.top, scale: fontScale).pane
            AppSearchPanel(query: Binding(get: { state.query }, set: state.setQuery), placeholder: state.model.placeholder,
                           cancel: state.cancelLabel, state: state.presentation, leading: booksHidden ? 0 : pane ?? 0,
                           autoFocus: state.focusRequested, contentDescription: "Library search query",
                           fieldIdentifier: LibraryBrowseTopBarSearchFieldTag, scrollReset: state.scrollReset,
                           onSearch: state.submit, onCancel: { state.leave(.Cancel) }, onClosed: state.finishClosing) {
                LibrarySearchPanelResults(state: state, width: proxy.size.width)
            }
        }
        .task(latest: state.revision) { try? await state.resolveSuggestions() }
        .task(latest: state.revision) { await state.prepareCovers() }
    }
}

public struct LibrarySearchPanelResults: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .body) private var fontScale: CGFloat = 1
    private static let recentRowFontScale: CGFloat = 1.4
    let state: LibrarySearchPanelState
    let width: CGFloat
    let still: Bool
    /// `still` lays every row out at once, for a picture.
    public init(state: LibrarySearchPanelState, width: CGFloat = 393, still: Bool = false) {
        self.state = state
        self.width = width
        self.still = still
    }

    public var body: some View {
        if still {
            VStack(alignment: .leading, spacing: .zero) { rows }
        } else {
            // The lazy stack keeps the covers in place of the first rows unless it starts over.
            LazyVStack(alignment: .leading, spacing: .zero) { rows }.id(state.displayingSearch)
        }
    }

    @ViewBuilder private var rows: some View {
        let displayed = state.resultsQuery
        let sections = state.sections
        if sections.contains(.hint) {
            Text(state.note).loopText(DesignTokens.Typography.bodyMedium)
                .foregroundStyle(colors.muted).padding(.horizontal, appGutter()).padding(.vertical, AppLayout.gridGap)
        }
        if sections.contains(.tags) {
            let version = state.revision
            AppSearchLabel("Filter by")
            ScrollView(.horizontal) {
                HStack(spacing: AppLayout.headingGap) {
                    ForEach(state.suggestions, id: \.chip) { suggestion in
                        LibrarySearchTagPill(suggestion: suggestion, covers: state.covers) {
                            state.choose(.FilterByTag(suggestion.chip), forQuery: displayed, suggestionVersion: version)
                        }
                    }
                }.padding(.horizontal, appGutter())
            }.scrollIndicators(.hidden).padding(.top, AppLayout.smallGap)
        }
        if sections.contains(.noMatches) {
            LoopEmptyMessage("No matches", body: state.preferIssueLabels ? "Try a number or part of a title." : "Try part of a name or a genre.") {
                LoopPrimaryAction("Clear search", icon: .ArrowForward) { state.clearNoMatches(forQuery: displayed) }
                    .accessibilityIdentifier("search-empty-clear")
            }.frame(maxWidth: .infinity)
                .padding(.horizontal, appGutter()).padding(.vertical, AppLayout.sectionGap)
        }
        if sections.contains(.books) {
            if state.displayingSearch {
                AppSearchLabel(state.resultsHeading, count: libraryIntegerLabel(state.model.results.count, locale: .current))
            } else {
                AppSearchLabel(state.restHeading, count: state.preferIssueLabels
                    ? libraryIntegerLabel(state.shown.count, locale: .current) : nil)
            }
            if state.picks == nil && !state.displayingSearch && fontScale < Self.recentRowFontScale && !size.isAccessibilitySize {
                RecentSearchCovers(state: state, displayed: displayed, width: width)
            } else {
                bookRows(displayed)
            }
        }
        if sections.contains(.showAll) {
            AppSearchEndRow(state.showAllLabel) { state.choose(.ShowAll, forQuery: displayed) }
                .padding(.horizontal, appGutter()).padding(.top, AppLayout.headingGap)
                .accessibilityIdentifier("search-show-all")
        }
    }

    private func bookRows(_ displayed: String) -> some View {
        let books = state.shown
        let columns = AppSearchPanelDefaults.columns(width: width, size: size)
        return ForEach(Array(stride(from: 0, to: books.count, by: columns)), id: \.self) { start in
            HStack(alignment: .top, spacing: AppSearchPanelDefaults.columnGap - AppSearchPanelDefaults.rowMargin * 2) {
                ForEach(start..<(start + columns), id: \.self) { index in
                    if books.indices.contains(index) {
                        row(books[index], displayed: displayed, divided: index >= columns)
                    } else {
                        Rectangle().opacity(.zero).frame(maxWidth: .infinity, maxHeight: .zero)
                    }
                }
            }.padding(.horizontal, appGutter() - AppSearchPanelDefaults.rowMargin)
        }
    }

    private func row(_ item: ReadableItem, displayed: String, divided: Bool) -> some View {
        VStack(spacing: .zero) {
            if divided { AppDivider().padding(.horizontal, AppSearchPanelDefaults.rowMargin) }
            LibrarySearchResultRow(item: item, query: displayed, preferIssueLabels: state.preferIssueLabels, progress: state.progress[item.id],
                isDownloaded: state.localIDs.contains(item.id), sorting: state.sorting,
                picked: state.picks?.contains(item.id), coverImageUrlProvider: state.coverURL,
                onCoverVisible: state.onCoverVisible) {
                    state.choose(.Open(item), forQuery: displayed)
                }
        }.frame(maxWidth: .infinity)
    }
}
