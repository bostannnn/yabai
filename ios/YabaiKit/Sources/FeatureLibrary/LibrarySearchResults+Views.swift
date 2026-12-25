import CoreModel
import SwiftUI
import YabaiUI

public struct LibrarySearchTagStrip: View {
    let suggestions: [LibrarySearchTagSuggestion]
    let onFilterByTag: (LibraryBrowseChip) -> Void
    public init(suggestions: [LibrarySearchTagSuggestion], onFilterByTag: @escaping (LibraryBrowseChip) -> Void) {
        self.suggestions = suggestions; self.onFilterByTag = onFilterByTag
    }
    public var body: some View {
        if !suggestions.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: AppLayout.headingGap) {
                    Text("Filter by").appTextStyle(AppTypography.chip)
                    ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                        AppChip(suggestion.chip.value, selected: false, count: Int32(clamping: suggestion.count), prefix: suggestion.chip.row.label) { onFilterByTag(suggestion.chip) }
                    }
                }
            }.scrollIndicators(.hidden)
        }
    }
}
public struct LibrarySearchResultRow: View {
    @Environment(\.loopColors) private var colors
    let item: ReadableItem; let query: String; let progress: ItemProgressSummary?; let downloaded: Bool; let highlighted: Bool
    let picked: Bool?
    let sorting: LibraryTagSorting; let coverURL: LibraryCoverURLProvider; let onClick: () -> Void
    public init(item: ReadableItem, query: String, progress: ItemProgressSummary? = nil, isDownloaded: Bool = false,
                highlighted: Bool = false, sorting: LibraryTagSorting = .init(), picked: Bool? = nil,
                coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }, onClick: @escaping () -> Void) {
        self.item = item; self.query = query; self.progress = progress; downloaded = isDownloaded; self.highlighted = highlighted
        self.picked = picked
        self.sorting = sorting; coverURL = coverImageUrlProvider; self.onClick = onClick
    }
    public var body: some View {
        let row = AppBookRow(item.libraryPrimaryText(), titleStyle: LoopType.title.adjusted(size: 20, lineHeight: 24),
                   onClick: onClick, contentPadding: AppSearchPanelDefaults.rowPadding) {
            ResolvedLibraryCover(item: item, coverImageUrlProvider: coverURL, isDownloaded: downloaded, isRead: progress?.isComplete == true, showReadBadge: false)
        } supporting: {
            if let line = item.librarySecondaryText() { AppBookRowLine(line) }
            if let snippet = librarySearchSnippet(item, query) {
                if snippet.source == .DESCRIPTION {
                    AppMarkedText(snippet.text, ranges: snippet.matches, highlighted: true).lineLimit(2)
                    AppBookRowLine(snippet.source.label)
                } else {
                    HStack(spacing: AppLayout.smallGap) {
                        AppBookRowLine(snippet.source == .GENRE ? LibraryBrowseRow.GENRE.label : sorting.kindOf(snippet.text).browseRow.label)
                        AppMarkedText(snippet.text, ranges: snippet.matches, highlighted: true).lineLimit(1)
                    }
                }
            }
        } trailing: {
            if let picked { AppCheckBox(checked: picked) }
            else if let label = try? librarySearchReadState(progress: progress) { AppBookRowLine(label) }
        }.background(colors.wash.opacity(highlighted ? 1 : 0), in: RoundedRectangle(cornerRadius: AppBookRowDefaults.cornerRadius))
        if let picked {
            row.accessibilityElement(children: .combine)
                .accessibilityAddTraits(picked ? .isSelected : [])
                .accessibilityValue(picked ? "Selected" : "Not selected")
        } else {
            row
        }
    }
}
