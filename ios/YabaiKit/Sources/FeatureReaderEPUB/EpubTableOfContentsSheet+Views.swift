import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubTableOfContentsSheet: View {
    let screen: EpubReaderScreenState
    let slot: ReaderPanelSlot
    private var entries: [EpubTocEntry] { screen.bookProgress.tocEntries }
    private var active: EpubTocEntry? { entries.activeEpubTocEntry(currentProgress: screen.currentProgress, currentHref: screen.currentHref) }
    var body: some View {
        ReaderPanel(visible: screen.panels.isContentsOpen, placement: .start, width: ReaderChromeDefaults.contentsWidth,
                    slot: slot, onDismissRequest: screen.panels.close, testTag: EpubTocSheetTag) {
            VStack(spacing: ReaderChromeDefaults.noGap) {
                AppPanelHeader("Contents", subtitle: epubTocSubtitle(bookTitle: screen.item.title, chapterCount: entries.epubTocChapterIndices().count),
                               onClose: screen.panels.close, closeIdentifier: EpubTocSheetTag + "-close")
                if entries.isEmpty {
                    Text("No table of contents").appTextStyle(DesignTokens.Typography.bodyMedium)
                        .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.gridGap)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: AppLayout.tinyGap) {
                                ForEach(entries, id: \.id) { entry in
                                    EpubTableOfContentsRow(entry: entry, selected: active?.id == entry.id,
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
                let chapter = entries.epubTocChapterPosition(active)
                ReaderPanelFooter(position: chapter.map { "Chapter \($0.index) of \($0.count)" } ?? "", percent: (try? buildEpubPercentLabel(screen.currentProgress)) ?? "") {
                    AppProgressBar(fraction: screen.currentProgress)
                }
            }
        }.appFloatingPanelExpandsToFullHeight()
    }
    private struct TocScrollKey: Hashable { let open: Bool; let active: String?; let entries: [EpubTocEntry] }
}
struct EpubTableOfContentsRow: View {
    let entry: EpubTocEntry; let selected: Bool; let finished: Bool; let throughLabel: String?; let action: () -> Void
    var body: some View {
        AppReaderChoiceRow(selected: selected, finished: finished && !selected, value: entry.position.map(String.init),
                           indent: CGFloat(tocRowIndent(entry.depth)), action: action) {
            HStack(spacing: AppLayout.headingGap) {
                Text(entry.title).appTextStyle(ReaderChromeDefaults.titleStyle).lineLimit(2)
                if let throughLabel { Text(throughLabel).appTextStyle(DesignTokens.Typography.labelMedium).lineLimit(1) }
            }
        }
    }
}
