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
    var body: some View {
        ReaderPanel(visible: screen.panels.isPreferencesOpen, placement: .end, width: ReaderChromeDefaults.settingsWidth,
                    slot: slot.settings(for: type), onDismissRequest: screen.panels.close, testTag: EpubPreferencesSheetTag,
                    height: screen.panels.fontPickerOpen ? .full : .reader) {
            EpubPreferencesPaneContent(screen: screen)
        }
    }
}
