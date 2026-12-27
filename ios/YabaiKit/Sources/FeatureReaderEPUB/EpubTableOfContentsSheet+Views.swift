import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubTableOfContentsSheet: View {
    @Environment(\.readerBookCover) private var cover
    @Environment(\.dynamicTypeSize) private var type
    let screen: EpubReaderScreenState
    let slot: ReaderPanelSlot

    var body: some View {
        ReaderPanel(visible: screen.panels.isContentsOpen, placement: .start, width: ReaderChromeDefaults.contentsWidth,
                    slot: slot, onDismissRequest: screen.panels.close, testTag: EpubTocSheetTag, height: .contents) {
            AppPanelHeader("Contents", onBack: screen.panels.close, onClose: screen.panels.close,
                           backContentDescription: "Back to reader", closeIdentifier: EpubTocSheetTag + "-close",
                           backIdentifier: EpubTocSheetTag + "-back")
            if screen.panels.isContentsOpen {
                contents(height: slot.sheetMaxHeight)
                    .padding(.horizontal, LoopControlType.inset)
            }
        }
    }

    private func contents(height: CGFloat) -> some View {
        let entries = screen.bookProgress.tocEntries
        let position = screen.chromePosition(preview: nil)
        let active = position.active
        let indices = entries.epubTocChapterIndices()
        let ordinals = Dictionary(uniqueKeysWithValues: indices.enumerated().map { ($0.element, $0.offset + 1) })
        let chapter = position.chapter.map { "Chapter \($0.index) of \($0.count)" }
            ?? epubTocSubtitle(bookTitle: "", chapterCount: indices.count)
        let showCover = !type.isAccessibilitySize && !screen.landscape && height > AppLayout.sheetWidth
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: ReaderChromeDefaults.noGap) {
                    LoopContentsBook(title: screen.item.title, position: chapter, cover: showCover ? cover : nil)
                    if entries.isEmpty {
                        Text("No table of contents").loopText(LoopType.body)
                    }
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        let selected = active?.id == entry.id
                        let number = ordinals[index]
                        LoopContentsRow(title: entry.title, ordinal: number.map { $0 < 10 ? "0\($0)" : String($0) },
                                        depth: entry.depth, selected: selected) {
                            screen.perform { try await screen.selectContents(entry) }
                        }
                        .accessibilityValue([number.map { "Chapter \($0)" }, entry.position.map { "Page \($0)" },
                                             selected ? (try? buildEpubPercentLabel(position.progress)) : nil]
                            .compactMap { $0 }.joined(separator: ", "))
                        .id(entry.id)
                    }
                }
            }
            .appSheetScrollContent()
            .scrollIndicators(.hidden)
            .task(latest: active?.id) {
                guard let active else { return }
                // Scroll just enough to expose the selected chapter, preserving the
                // cover and the start of the list whenever they already fit.
                await Task.yield()
                proxy.scrollTo(active.id)
            }
        }
    }
}
