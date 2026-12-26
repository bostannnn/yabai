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
  @State private var tab = ComicSettingsTab.reading

  var body: some View {
    ReaderPanel(visible: isOpen, placement: .end, width: ReaderChromeDefaults.contentsWidth,
      slot: settingsSlot, onDismissRequest: onDismiss, testTag: ComicsPreferencesSheetTag) {
      ReaderSettingsHeader(identifier: ComicsPreferencesSheetTag + "-close", onDone: onDismiss)
      ReaderSettingsTabs(ComicSettingsTab.allCases.map { ($0, $0.rawValue) }, selected: tab) { tab = $0 }
      ScrollView {
        ComicSettingsChoices(reader: reader, tab: tab, pageNumbersVisible: pageNumbersVisible,
          onPageNumbersVisibleChanged: onPageNumbersVisibleChanged)
      }.appSheetScrollContent()
    }
  }

  // The bars leave while settings are open, so the side panel can use their space.
  private var settingsSlot: ReaderPanelSlot {
    let height = slot.windowHeight.map { $0 * LoopPageLayout.settingsFraction } ?? slot.sheetMaxHeight
    return .init(sheetMaxHeight: min(height, slot.sheetMaxHeight), windowHeight: slot.windowHeight)
  }
}

enum ComicSettingsTab: String, CaseIterable {
  case reading = "Reading", display = "Display"
}

struct ComicSettingsChoices: View {
  let reader: ComicsReaderState
  let tab: ComicSettingsTab
  let pageNumbersVisible: Bool
  let onPageNumbersVisibleChanged: (Bool) -> Void
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      switch tab {
      case .reading: reading
      case .display: display
      }
    }
    .padding(AppLayout.inset)
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(reduced ? nil : AppMotion.spatial, value: reader.readerMode)
  }

  @ViewBuilder private var reading: some View {
    choices("Layout") {
      options {
        ForEach(ComicReaderMode.allCases, id: \.self) { mode in
          ReaderIconOption(label: mode.label, icon: mode == .paged ? "pageY" : "scrollY",
            selected: reader.readerMode == mode) { try? reader.onReaderModeChanged(mode: mode) }
        }
      }
    }
    choices("Direction") {
      options {
        ForEach(ComicReadingDirection.allCases, id: \.self) { direction in
          ReaderIconOption(label: comicReadingDirectionLabel(direction: direction),
            icon: direction == .ltr ? "next" : "prev", selected: reader.readingDirection == direction) {
              reader.onReadingDirectionChanged(direction: direction)
            }
        }
      }
    }
    if reader.readerMode == .verticalScroll {
      hint("Scroll vertically through the issue. Switch to Paged for spreads and page turns.")
    } else {
      choices("Pages") {
        LoopPageLayoutChoices(ComicSpreadMode.allCases, selected: reader.spreadMode, label: { $0.label },
          glyph: { $0 == .Auto ? "autoY" : $0 == .Single ? "singleY" : "spreadY" }) {
            reader.onSpreadModeChanged(spreadMode: $0)
          }
      }
    }
  }

  @ViewBuilder private var display: some View {
    if reader.readerMode == .verticalScroll {
      hint("Page turns and fit are available in Paged mode.")
    } else {
      choices("Fit") {
        AppSegmentedRow {
          ForEach(ComicPageFitMode.allCases, id: \.self) { fit in
            AppSegment(comicPageFitLabel(fitMode: fit), selected: reader.pageFitMode == fit) {
              reader.onPageFitModeChanged(fitMode: fit)
            }
          }
        }
      }
      choices("Page turn") {
        options {
          ForEach(PageTurnStyle.allCases, id: \.self) { turn in
            ReaderIconOption(label: turn.label, icon: turn == .Slide ? "slideY" : "curlY",
              selected: reader.pageTurnStyle == turn) { reader.onPageTurnStyleChanged(pageTurnStyle: turn) }
          }
        }
      }
    }
    HStack(spacing: AppLayout.headingGap) {
      Text("Hide page numbers").loopText(LoopControlType.row).accessibilityHidden(true)
      Spacer()
      AppSwitch(checked: !pageNumbersVisible, label: "Hide page numbers") { onPageNumbersVisibleChanged(!$0) }
    }.frame(minHeight: LoopReaderLayout.rowHeight)
  }

  private func hint(_ text: String) -> some View {
    Text(text).loopText(LoopControlType.hint).foregroundStyle(colors.muted)
  }

  private func choices(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      ReaderChoiceLabel(title)
      content()
    }
  }

  private func options(@ViewBuilder content: () -> some View) -> some View {
    let layout = type >= .xxLarge ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
      : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
    return layout { content() }
  }
}
