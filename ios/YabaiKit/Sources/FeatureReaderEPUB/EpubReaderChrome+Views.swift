import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubReaderChrome: View {
    let screen: EpubReaderScreenState
    @State private var preview: Float?

    var body: some View {
        let open = screen.panels.isContentsOpen
        let preferences = screen.panels.isPreferencesOpen
        ReaderControlsFrame(panel: preferences ? .settings : open ? .pages : .none,
                            landscape: screen.landscape, safeArea: screen.safeArea) {
            LoopReaderAction("left", "Leave reader", "reader-back", action: screen.back)
            LoopReaderHeading(title: screen.item.title, subtitle: position.subtitle)
                .accessibilityIdentifier(screen.pageIdentifier)
            LoopReaderAction("Aa", "Reading settings", "reader-settings", action: screen.togglePreferences)
        } dock: {
            LoopReaderAction("list", "Table of contents", "reader-contents", action: screen.toggleContents)
            slider
            if screen.canFinishBook {
                LoopReaderAction("check", "Finish book", "epub-finish", action: screen.finishBook)
            }
        } panels: { slot in
            panelContent(slot: slot)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier(EpubReaderOverlayTag)
    }

    private var position: EpubChromePosition { screen.chromePosition(preview: preview) }

    var slider: EpubReadingSlider {
        EpubReadingSlider(screen: screen, position: position, onPreview: { preview = $0 })
    }

    func panelContent(slot: ReaderPanelSlot) -> TupleView<(EpubTableOfContentsSheet, EpubPreferencesSheet)> {
        TupleView((EpubTableOfContentsSheet(screen: screen, slot: slot), EpubPreferencesSheet(screen: screen, slot: slot)))
    }
}

struct EpubReadingSlider: View {
    let screen: EpubReaderScreenState
    let position: EpubChromePosition
    let onPreview: (Float?) -> Void

    var positionLabel: String { buildEpubDockPositionLabel(position: position.page, pageCount: position.total) }
    var pageValue: String {
        if let second = position.second { return "Pages \(position.page)–\(second) of \(position.total)" }
        guard position.page > 0 else { return positionLabel }
        return position.total > 0 ? "Page \(position.page) of \(position.total)" : "Page \(position.page)"
    }

    var body: some View {
        let percent = (try? buildEpubPercentLabel(position.progress)) ?? ""
        ReaderDockSeek(position: Float(position.progress), marks: screen.bookProgress.chapterMarks, percent: percent, label: position.counter,
                       reversed: screen.navigator?.effectiveReadingProgression == .RTL, accessibilityValue: pageValue,
                       onPreview: onPreview, onSeek: { value in
            screen.perform { try await screen.seek(value) }
        }, onStep: adjust)
    }

    func adjust(_ direction: AccessibilityAdjustmentDirection) {
        screen.perform {
            screen.readerTouched = true
            switch direction {
            case .increment: _ = try await screen.navigator?.goForward(animated: !screen.reduceMotion)
            case .decrement: _ = try await screen.navigator?.goBackward(animated: !screen.reduceMotion)
            @unknown default: break
            }
        }
    }
}
