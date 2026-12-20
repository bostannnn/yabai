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
  @State private var display = false
  var body: some View {
    ReaderPanel(visible: isOpen, placement: .topEnd, width: ReaderChromeDefaults.settingsWidth,
      slot: slot, onDismissRequest: onDismiss, testTag: ComicsPreferencesSheetTag) {
      AppPanelHeader("Reading settings", onClose: onDismiss, closeIdentifier: ComicsPreferencesSheetTag + "-close")
        .environment(\.loopSheet, true)
      ScrollView {
        VStack(spacing: ReaderChromeDefaults.noGap) {
          HStack(spacing: AppLayout.inset) {
            LoopViewTab("Reading", selected: !display) { display = false }
            LoopViewTab("Display", selected: display) { display = true }
          }.frame(maxWidth: .infinity, alignment: .leading).loopReaderTabs().padding(.horizontal, AppLayout.inset)
          if display {
            AppChoiceRow("Page turn", options: PageTurnStyle.allCases, selected: reader.pageTurnStyle,
              onSelected: { reader.onPageTurnStyleChanged(pageTurnStyle: $0) }, optionLabel: { $0.label }, enabled: paged)
            AppChoiceRow("Fit", options: ComicPageFitMode.allCases, selected: reader.pageFitMode,
              onSelected: { reader.onPageFitModeChanged(fitMode: $0) }, optionLabel: { comicPageFitLabel(fitMode: $0) }, enabled: paged, stacked: true)
            ReaderPageNumberChoiceRow(visible: pageNumbersVisible, onVisibleChanged: onPageNumbersVisibleChanged)
          } else {
            AppChoiceRow("Layout", options: ComicReaderMode.allCases, selected: reader.readerMode,
              onSelected: { try? reader.onReaderModeChanged(mode: $0) }, optionLabel: { $0.label })
            AppChoiceRow("Direction", options: ComicReadingDirection.allCases, selected: reader.readingDirection,
              onSelected: { reader.onReadingDirectionChanged(direction: $0) }, optionLabel: { comicReadingDirectionLabel(direction: $0) })
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
              Text("Pages").loopText(LoopControlType.hint)
              LoopPageLayoutChoices(ComicSpreadMode.allCases, selected: reader.spreadMode, label: { $0.label },
                glyph: { $0 == .Auto ? "autoY" : $0 == .Single ? "singleY" : "spreadY" }) {
                reader.onSpreadModeChanged(spreadMode: $0)
              }
            }
            .padding(.horizontal, AppLayout.inset).disabled(!paged).opacity(paged ? 1 : AppLayout.disabledAlpha)
          }
        }.padding(.bottom, AppLayout.controlInset)
      }.appSheetScrollContent()
    }
  }
  private var paged: Bool { reader.readerMode == .paged }
}
