import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubReaderChrome: View {
    let screen: EpubReaderScreenState
    var body: some View {
        ReaderChromeFrame(panelOpen: screen.panels.current != nil, onDismissPanel: screen.panels.close) {
            ReaderTopBar(title: screen.item.title,
                subtitle: epubReaderSubtitle(chapterTitle: screen.bookProgress.tocEntries.currentEpubChapterTitle(currentProgress: screen.currentProgress, currentHref: screen.currentHref), author: screen.item.bookMetadata?.primaryAuthor()),
                titleIdentifier: screen.pageIdentifier, onBack: screen.back) {
                ReaderBarButton(.preferences, onClick: screen.togglePreferences, active: screen.panels.isPreferencesOpen)
            }
        } dock: {
            ReaderDock {
                ReaderBarButton(.contents, onClick: screen.toggleContents, active: screen.panels.isContentsOpen)
                slider
            }
        } panels: { slot in
            panelContent(slot: slot)
        }.accessibilityIdentifier(EpubReaderOverlayTag)
    }
    private var spreadValue: String? {
        guard screen.publication?.model.isEpubReflowableSpread(screen.preferences.layoutMode) == true,
            !screen.framePage.isSecondColumnBlank, let second = screen.secondSpreadPage,
            screen.currentPage > 0, second > screen.currentPage, second <= screen.pageCount else { return nil }
        return "Pages \(screen.currentPage)–\(second) of \(screen.pageCount)"
    }
    var slider: ReaderDockProgress {
        let progress = epubDockProgress(progress: screen.currentProgress, position: screen.currentPage, pageCount: screen.pageCount)
        return ReaderDockProgress(progress: Float(progress), percentLabel: (try? buildEpubPercentLabel(progress)) ?? "",
            positionLabel: buildEpubDockPositionLabel(position: screen.currentPage, pageCount: screen.pageCount),
            page: screen.currentPage, pageCount: screen.pageCount, pageValue: spreadValue,
            onPageTurn: { target in
                screen.perform {
                    screen.readerTouched = true
                    switch target {
                    case .Next: _ = try await screen.navigator?.goForward(animated: true)
                    case .Previous: _ = try await screen.navigator?.goBackward(animated: true)
                    }
                }
            },
            chapterMarks: screen.bookProgress.chapterMarks,
            onProgressSelected: { value in screen.perform { try await screen.seek(value) } })
    }
    func panelContent(slot: ReaderPanelSlot) -> TupleView<(EpubTableOfContentsSheet, EpubPreferencesSheet)> {
        TupleView((EpubTableOfContentsSheet(screen: screen, slot: slot), EpubPreferencesSheet(screen: screen, slot: slot)))
    }
}
