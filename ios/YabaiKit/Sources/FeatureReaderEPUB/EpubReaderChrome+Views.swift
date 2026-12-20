import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubReaderChrome: View {
    let screen: EpubReaderScreenState
    @Environment(\.readerDockReach) private var dockReach
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @State private var preview: Float?

    var body: some View {
        let open = screen.panels.isContentsOpen
        let preferences = screen.panels.isPreferencesOpen
        GeometryReader { proxy in
            let safe = screen.safeArea
            let fullHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            let slot = readerChromeGeometry(window: .init(width: proxy.size.width, height: fullHeight),
                safeArea: safe, dockHeight: LoopReaderLayout.barHeight, panelOpen: preferences || open).slot
            let top = screen.landscape ? LoopReaderLayout.gutter : max(LoopReaderLayout.headerOffset, safe.top - LoopReaderLayout.safeOverlap)
            let bottom = max(LoopReaderLayout.dockOffset, safe.bottom - LoopReaderLayout.safeOverlap)
            ZStack {
                if !preferences {
                    VStack(spacing: ReaderChromeDefaults.noGap) {
                        LoopReaderBar {
                            LoopReaderAction("left", "Leave reader", "reader-back", action: screen.back)
                            LoopReaderHeading(title: screen.item.title, subtitle: position.subtitle)
                                .accessibilityIdentifier(screen.pageIdentifier)
                            LoopReaderAction("Aa", "Reading settings", "reader-settings", action: screen.togglePreferences)
                        }
                        Spacer(minLength: ReaderChromeDefaults.noGap)
                        LoopReaderBar {
                            LoopReaderAction("list", "Table of contents", "reader-contents", action: screen.toggleContents)
                            slider
                            LoopReaderAction("check", "Finish book", "epub-finish", action: screen.finishBook)
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .padding(.horizontal, LoopReaderLayout.gutter)
                    .padding(.top, top).padding(.bottom, bottom)
                    .ignoresSafeArea(.container, edges: .vertical)
                    .blur(radius: open && !opaque ? LoopReaderLayout.sheetBlur : 0)
                    .accessibilityHidden(open)
                    .allowsHitTesting(!open)
                }
                AppFloatingPanelScrim(visible: preferences, onDismissRequest: screen.panels.close)
                panelContent(slot: slot)
            }
            .onChange(of: preferences || open, initial: true) { _, opened in
                dockReach?.value = opened ? 0 : LoopReaderLayout.barHeight + bottom
            }
        }
        .onDisappear { dockReach?.value = 0 }
        .accessibilityIdentifier(EpubReaderOverlayTag)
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
        LoopReaderProgress(value: Float(position.progress), reversed: screen.navigator?.effectiveReadingProgression == .RTL,
                           percent: percent, position: position.counter, onPreview: onPreview) { value in
            screen.perform { try await screen.seek(value) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading position")
        .accessibilityIdentifier("reader-page-slider")
        .accessibilityValue(pageValue)
        .accessibilityCustomContent("Progress", Text(percent), importance: .high)
        .accessibilityAdjustableAction(adjust)
    }

    func adjust(_ direction: AccessibilityAdjustmentDirection) {
        screen.perform {
            screen.readerTouched = true
            switch direction {
            case .increment: _ = try await screen.navigator?.goForward(animated: true)
            case .decrement: _ = try await screen.navigator?.goBackward(animated: true)
            @unknown default: break
            }
        }
    }
}
