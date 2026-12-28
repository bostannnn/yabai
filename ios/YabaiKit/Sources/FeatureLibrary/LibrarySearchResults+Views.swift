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

/// A value the words name. It filters All books.
struct LibrarySearchTagPill: View {
    @Environment(\.loopColors) private var colors
    let suggestion: LibrarySearchTagSuggestion
    let covers: LibraryFilterCovers?
    let onClick: () -> Void

    var body: some View {
        let chip = suggestion.chip
        AppCoverButton("\(chip.value), \(chip.row.label), \(bookCountLabel(count: suggestion.count))", action: onClick) {
            HStack(spacing: AppLayout.headingGap) {
                if let panel = chip.filterPanel, let covers {
                    LibraryValueJackets(covers: covers, panel: panel, value: chip.value, width: AppSearchPanelDefaults.pillJacket)
                        .accessibilityHidden(true)
                }
                Text(chip.value).loopText(LoopControlType.command).foregroundStyle(colors.onBackground)
                Text(libraryIntegerLabel(suggestion.count, locale: .current)).loopText(LoopControlType.caption)
                    .monospacedDigit().foregroundStyle(colors.muted)
            }
            .lineLimit(1).fixedSize()
            .padding(.leading, AppLayout.actionGap).padding(.trailing, AppLayout.sheetLabelTop)
            .frame(minHeight: AppSearchFieldDefaults.height)
            .background(colors.soft, in: Capsule())
            .overlay { if colors.highContrast { Capsule().strokeBorder(colors.muted) } }
        }
    }
}

public struct LibrarySearchResultRow: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var size
    let title: String
    let onCoverVisible: LibraryCoverVisibleAction
    let item: ReadableItem; let query: String; let progress: ItemProgressSummary?; let downloaded: Bool; let highlighted: Bool
    let picked: Bool?
    let sorting: LibraryTagSorting; let coverURL: LibraryCoverURLProvider; let onClick: () -> Void
    public init(item: ReadableItem, query: String, preferIssueLabels: Bool = false, progress: ItemProgressSummary? = nil, isDownloaded: Bool = false,
                highlighted: Bool = false, sorting: LibraryTagSorting = .init(), picked: Bool? = nil,
                coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl },
                onCoverVisible: @escaping LibraryCoverVisibleAction = { _, _ in }, onClick: @escaping () -> Void) {
        title = preferIssueLabels ? itemSeriesBrowsePrimaryText(item: item) : item.libraryPrimaryText()
        self.onCoverVisible = onCoverVisible
        self.item = item; self.query = query; self.progress = progress; downloaded = isDownloaded; self.highlighted = highlighted
        self.picked = picked
        self.sorting = sorting; coverURL = coverImageUrlProvider; self.onClick = onClick
    }
    var byline: String? {
        item.librarySecondaryText().flatMap {
            textEquals($0, title) || item.repeatsNumber(title: title, issueTitle: $0) ? nil : $0
        }
    }
    public var body: some View {
        let row = AppBookRow(title, titleStyle: AppSearchPanelDefaults.resultTitle,
                   onClick: onClick, contentPadding: AppSearchPanelDefaults.rowPadding,
                   coverWidth: AppBookRowDefaults.largeCoverWidth, titleLineLimit: size.isAccessibilitySize ? 2 : 1,
                   highlight: query) {
            VisibleResolvedLibraryCover(item: item, coverImageUrlProvider: coverURL, onCoverVisible: onCoverVisible,
                isDownloaded: downloaded, isRead: progress?.isComplete == true, showReadBadge: false)
        } supporting: {
            let read = try? librarySearchReadState(progress: progress)
            if let author = byline, let read {
                HStack(spacing: .zero) {
                    AppBookRowLine(author, highlight: query)
                    AppBookRowLine(" · " + read).layoutPriority(1)
                }.accessibilityElement(children: .ignore).accessibilityLabel(author + " · " + read)
            } else if let line = byline ?? read {
                AppBookRowLine(line, highlight: byline == nil ? nil : query)
            }
            if let snippet = librarySearchSnippet(item, query) {
                if snippet.source == .DESCRIPTION {
                    VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                        AppMarkedText(snippet.text, ranges: snippet.matches, highlighted: true).lineLimit(2)
                        AppBookRowLine(snippet.source.label)
                    }
                } else {
                    HStack(spacing: AppLayout.smallGap) {
                        AppBookRowLine(snippet.source == .GENRE ? LibraryBrowseRow.GENRE.label : sorting.kindOf(snippet.text).browseRow.label)
                        AppMarkedText(snippet.text, ranges: snippet.matches, highlighted: true).lineLimit(1)
                    }
                }
            }
        } trailing: {
            if let picked { AppRoundCheck(checked: picked) }
            else { AppSearchArrow() }
        }.appDynamicType().background(colors.wash.opacity(highlighted ? 1 : 0), in: RoundedRectangle(cornerRadius: AppBookRowDefaults.cornerRadius))
        if let picked {
            row.accessibilityElement(children: .combine)
                .accessibilityAddTraits(picked ? .isSelected : [])
                .accessibilityValue(picked ? "Selected" : "Not selected")
        } else {
            row.accessibilityElement(children: .combine)
        }
    }
}
