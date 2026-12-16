import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubTableOfContentsSheet: View {
    @Environment(\.readerBookCover) private var cover
    @Environment(\.appTheme) private var theme
    @Environment(\.dynamicTypeSize) private var type
    let screen: EpubReaderScreenState
    let slot: ReaderPanelSlot
    private var entries: [EpubTocEntry] { screen.bookProgress.tocEntries }
    private var active: EpubTocEntry? { entries.activeEpubTocEntry(currentProgress: screen.currentProgress, currentHref: screen.currentHref) }
    var body: some View {
        let chapterIndices = entries.epubTocChapterIndices()
        let chapter = entries.epubTocChapterPosition(active)
        let position = chapter.map { "Chapter \($0.index) of \($0.count)" } ?? ""
        // Leave space for the heading, footer and at least three chapter rows.
        let needed = AppCoverStackDefaults.width + AppLayout.rowHeight * 5 + AppLayout.sectionGap
        let compact = type.isAccessibilitySize || slot.sheetMaxHeight < needed || cover == nil
        let ordinals = Dictionary(chapterIndices.enumerated().map { (entries[$0.element].id, $0.offset + 1) }, uniquingKeysWith: { first, _ in first })
        ReaderPanel(visible: screen.panels.isContentsOpen, placement: .start, width: ReaderChromeDefaults.contentsWidth,
                    slot: slot, onDismissRequest: screen.panels.close, testTag: EpubTocSheetTag) {
            VStack(spacing: ReaderChromeDefaults.noGap) {
                AppPanelHeader("Contents", subtitle: compact ? epubTocSubtitle(bookTitle: screen.item.title, chapterCount: chapterIndices.count) : nil,
                               onClose: screen.panels.close, closeIdentifier: EpubTocSheetTag + "-close").environment(\.loopSheet, true)
                if !compact, let cover {
                    let detail = position.isEmpty ? epubTocSubtitle(bookTitle: "", chapterCount: chapterIndices.count) : position
                    let colors = readerOverlayTokens(theme: theme).colors
                    HStack(spacing: AppBookRowDefaults.coverGap) {
                        cover
                            .frame(width: AppCoverStackDefaults.coverWidth, height: AppCoverStackDefaults.width)
                            .clipShape(AppCoverShape()).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                            Text(screen.item.title).loopText(LoopType.compactTitle, naturalHeight: true)
                                .foregroundStyle(colors.primaryText.color).lineLimit(2)
                            if !detail.isEmpty {
                                Text(detail).loopText(LoopType.caption).foregroundStyle(colors.secondaryText.color)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.gridGap)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("epub-contents-book")
                }
                if entries.isEmpty {
                    Text("No table of contents").appTextStyle(DesignTokens.Typography.bodyMedium)
                        .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.gridGap)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: AppLayout.tinyGap) {
                                ForEach(entries, id: \.id) { entry in
                                    EpubTableOfContentsRow(entry: entry, ordinal: ordinals[entry.id], selected: active?.id == entry.id,
                                        finished: entry.isEpubTocEntryFinished(active),
                                        throughLabel: active?.id == entry.id ? entries.epubTocEntryFraction(entry, currentProgress: screen.currentProgress).flatMap { try? epubTocThroughLabel($0) } : nil) {
                                        screen.perform { try await screen.selectContents(entry) }
                                    }.id(entry.id)
                                }
                            }.padding(.horizontal, AppLayout.actionGap)
                        }.task(id: TocScrollKey(open: screen.panels.isContentsOpen, active: active?.id, entries: entries)) {
                            guard screen.panels.isContentsOpen, let active, let index = entries.firstIndex(where: { textEquals($0.id, active.id) }) else { return }
                            proxy.scrollTo(entries[max(0, index - EpubTocRowsAboveActive)].id, anchor: .top)
                        }
                    }.frame(idealHeight: slot.sheetMaxHeight)
                }
                let page = screen.currentPage > 0 && screen.pageCount >= screen.currentPage
                    ? "Page \(screen.currentPage) of \(screen.pageCount)" : ""
                ReaderPanelFooter(position: compact ? position : page, percent: (try? buildEpubPercentLabel(screen.currentProgress)) ?? "") {
                    // The footer announces position and percent together.
                    AppProgressBar(fraction: screen.currentProgress).accessibilityHidden(true)
                }.accessibilityElement(children: .combine)
            }
        }.appFloatingPanelExpandsToFullHeight()
    }
    private struct TocScrollKey: Hashable { let open: Bool; let active: String?; let entries: [EpubTocEntry] }
}
struct EpubTableOfContentsRow: View {
    let entry: EpubTocEntry
    let ordinal: Int?
    let selected: Bool
    let finished: Bool
    let throughLabel: String?
    let action: () -> Void
    @Environment(\.appTheme) private var theme
    var body: some View {
        let colors = readerOverlayTokens(theme: theme).colors
        let ink = selected ? colors.accent : finished ? colors.secondaryText : colors.primaryText
        VStack(spacing: ReaderChromeDefaults.noGap) {
            AppDivider()
            AppReaderChoiceRow(finished: finished && !selected, value: entry.position.map(String.init),
                               indent: CGFloat(tocRowIndent(entry.depth)), action: action) {
                HStack(spacing: AppLayout.headingGap) {
                    Text(ordinal.map { $0 < 10 ? "0\($0)" : String($0) } ?? "")
                        .loopText(LoopType.caption).monospacedDigit()
                        .foregroundStyle((selected ? ink : colors.secondaryText).color)
                        .frame(minWidth: AppLayout.dialogInset, alignment: .leading)
                    VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                        Text(entry.title).loopText(LoopType.chapterTitle).lineLimit(2)
                        if let throughLabel { Text(throughLabel).loopText(LoopType.caption) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if selected { AppIcon(.MenuBook, size: AppLayout.smallIcon).accessibilityHidden(true) }
                }.foregroundStyle(ink.color)
            }.accessibilityLabel(entry.title)
                .accessibilityValue([ordinal.map { "Chapter \($0)" }, throughLabel, entry.position.map { "Page \($0)" },
                                     finished && !selected ? "Read" : nil].compactMap { $0 }.joined(separator: ", "))
                .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}
