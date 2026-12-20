import Observation

@MainActor @Observable final class EpubReaderPanels {
    enum Panel { case contents, preferences }
    private(set) var current: Panel?
    var selectedTab = EpubPreferencesTab.Text
    var fontPickerOpen = false
    var isContentsOpen: Bool { current == .contents }
    var isPreferencesOpen: Bool { current == .preferences }
    func toggle(_ panel: Panel) { let next = current == panel ? nil : panel; close(); current = next }
    func close() { current = nil; fontPickerOpen = false }
    @discardableResult func back() -> Bool {
        guard current != nil else { return false }
        if fontPickerOpen { fontPickerOpen = false } else { close() }
        return true
    }
}

import FeatureReaderCore
import SwiftUI
struct EpubPreferencesSheet: View {
    let screen: EpubReaderScreenState
    let slot: ReaderPanelSlot
    @Environment(\.dynamicTypeSize) private var type
    private var panelSlot: ReaderPanelSlot {
        // Keep the tab strip stationary across all settings, including
        // publisher mode. Only the body scrolls when the viewport is short.
        guard let height = slot.windowHeight else { return slot }
        let preferred = type > .large ? height * 0.7 : min(516, height * 0.61)
        return .init(sheetMaxHeight: min(slot.sheetMaxHeight, preferred),
                     topBarInset: slot.topBarInset, windowHeight: height)
    }
    var body: some View {
        ReaderPanel(visible: screen.panels.isPreferencesOpen, placement: .end, width: ReaderChromeDefaults.settingsWidth,
                    slot: panelSlot, onDismissRequest: screen.panels.close, testTag: EpubPreferencesSheetTag,
                    height: screen.panels.fontPickerOpen ? .full : .reader) {
            EpubPreferencesPaneContent(screen: screen)
        }
    }
}
