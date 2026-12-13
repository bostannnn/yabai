import FeatureReaderCore
import FeatureReaderPreferences
import SwiftUI
import YabaiUI

struct ComicsReaderPreferencesSheet: View {
  let reader: ComicsReaderState
  let pageNumbersVisible: Bool
  let isOpen: Bool
  let slot: ReaderPanelSlot
  let onDismiss: () -> Void
  let onPageNumbersVisibleChanged: (Bool) -> Void
  var body: some View {
    ReaderPanel(visible: isOpen, placement: .topEnd, width: ReaderChromeDefaults.settingsWidth,
      slot: slot, onDismissRequest: onDismiss, testTag: ComicsPreferencesSheetTag) {
      AppPanelHeader("Reading settings", onClose: onDismiss, closeIdentifier: ComicsPreferencesSheetTag + "-close")
      ScrollView {
        VStack(spacing: ReaderChromeDefaults.noGap) {
          AppChoiceRow("Layout", options: ComicReaderMode.allCases, selected: reader.readerMode,
            onSelected: { try? reader.onReaderModeChanged(mode: $0) }, optionLabel: { $0.label })
          AppChoiceRow("Direction", options: ComicReadingDirection.allCases, selected: reader.readingDirection,
            onSelected: { reader.onReadingDirectionChanged(direction: $0) }, optionLabel: { comicReadingDirectionLabel(direction: $0) })
          AppChoiceRow("Pages", options: ComicSpreadMode.allCases, selected: reader.spreadMode,
            onSelected: { reader.onSpreadModeChanged(spreadMode: $0) }, optionLabel: { $0.label }, enabled: paged)
          AppChoiceRow("Page turn", options: PageTurnStyle.allCases, selected: reader.pageTurnStyle,
            onSelected: { reader.onPageTurnStyleChanged(pageTurnStyle: $0) }, optionLabel: { $0.label }, enabled: paged)
          AppChoiceRow("Fit", options: ComicPageFitMode.allCases, selected: reader.pageFitMode,
            onSelected: { reader.onPageFitModeChanged(fitMode: $0) }, optionLabel: { comicPageFitLabel(fitMode: $0) }, enabled: paged)
          ReaderPageNumberChoiceRow(visible: pageNumbersVisible, onVisibleChanged: onPageNumbersVisibleChanged)
        }.padding(.bottom, AppLayout.controlInset)
      }
    }
  }
  private var paged: Bool { reader.readerMode == .paged }
}
