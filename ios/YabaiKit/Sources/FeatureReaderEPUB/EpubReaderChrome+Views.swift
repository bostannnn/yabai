import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubReaderChrome: View {
    let screen: EpubReaderScreenState
    var body: some View {
        ReaderChromeFrame(panelOpen: screen.panels.current != nil, onDismissPanel: screen.panels.close) {
            ReaderTopBar(title: screen.item.title,
                subtitle: epubReaderSubtitle(chapterTitle: screen.bookProgress.tocEntries.currentEpubChapterTitle(currentProgress: screen.currentProgress, currentHref: screen.currentHref), author: screen.item.bookMetadata?.primaryAuthor()), onBack: screen.back) {
                ReaderBarButton(icon: .FormatSize, contentDescription: "Reader preferences", onClick: screen.togglePreferences, active: screen.panels.isPreferencesOpen)
            }
        } dock: {
            ReaderDock {
                ReaderBarButton(icon: .Toc, contentDescription: "Table of contents", onClick: screen.toggleContents, active: screen.panels.isContentsOpen)
                let progress = epubDockProgress(progress: screen.currentProgress, position: screen.currentPage, pageCount: screen.pageCount)
                ReaderDockProgress(progress: Float(progress), percentLabel: (try? buildEpubPercentLabel(progress)) ?? "",
                    positionLabel: buildEpubDockPositionLabel(position: screen.currentPage, pageCount: screen.pageCount),
                    chapterMarks: screen.bookProgress.chapterMarks,
                    onProgressSelected: { value in screen.perform { try await screen.seek(value) } })
            }
        } panels: { slot in
            panelContent(slot: slot)
        }.accessibilityIdentifier(EpubReaderOverlayTag)
    }
    func panelContent(slot: ReaderPanelSlot) -> TupleView<(EpubTableOfContentsSheet, EpubPreferencesSheet)> {
        TupleView((EpubTableOfContentsSheet(screen: screen, slot: slot), EpubPreferencesSheet(screen: screen, slot: slot)))
    }
}
