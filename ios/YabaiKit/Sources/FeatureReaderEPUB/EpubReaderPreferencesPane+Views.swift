import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubPreferencesPaneContent: View {
    let screen: EpubReaderScreenState
    private var p: EpubReaderPreferences { screen.preferences }
    var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            if screen.panels.fontPickerOpen {
                AppPanelHeader("Font", onBack: { screen.panels.fontPickerOpen = false }, onClose: screen.panels.close,
                               closeIdentifier: EpubPreferencesSheetTag + "-close")
                ScrollView { EpubFontPicker(screen: screen).padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.inset) }
            } else {
                AppPanelHeader("Reading settings", onClose: screen.panels.close, closeIdentifier: EpubPreferencesSheetTag + "-close")
                AppSegmentedRow {
                    ForEach(EpubPreferencesTab.allCases, id: \.self) { tab in
                        AppSegment(tab.label, selected: screen.panels.selectedTab == tab) { screen.panels.selectedTab = tab }
                    }
                }.padding(.horizontal, AppLayout.inset)
                ScrollView {
                    VStack(spacing: ReaderChromeDefaults.noGap) {
                        switch screen.panels.selectedTab {
                        case .Text: textSection
                        case .Page: pageSection
                        case .Layout: layoutSection
                        }
                    }.padding(.bottom, AppLayout.gridGap)
                }
            }
        }.animation(AppMotion.spatial, value: screen.panels.fontPickerOpen)
            .animation(AppMotion.effects, value: screen.panels.selectedTab)
    }
    private var textSection: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            AppChoiceRow("Typography", options: EpubTypographyMode.allCases, selected: p.typographyMode,
                onSelected: { value in screen.editPreferences { $0.typographyMode = value } }, optionLabel: epubTypographyModeLabel)
            if p.typographyMode == .Original {
                EpubPublisherSummary(labels: ["Font", "Text size", "Line height", "Alignment"])
            } else {
                AppReaderChoiceRow(action: { screen.panels.fontPickerOpen = true }) {
                    HStack {
                        Text("Font"); Spacer()
                        Text(p.fontFamily.label).font(EpubFontPreview.font(p.fontFamily, directory: screen.fontsDirectory, size: DesignTokens.Typography.bodyMedium.size))
                        AppIcon(.NavigateNext)
                    }.appTextStyle(DesignTokens.Typography.bodyMedium)
                }.padding(.horizontal, AppLayout.inset)
                AppStepperRow("Text size", valueLabel: formatEpubFontSizeValue(p.fontSize),
                    onDecrement: { step(-1) }, onIncrement: { step(1) },
                    canDecrement: (try? canStepEpubFontSize(p.fontSize, direction: -1)) ?? false,
                    canIncrement: (try? canStepEpubFontSize(p.fontSize, direction: 1)) ?? false)
                AppSliderRow("Line height", value: Binding(get: { p.lineHeight }, set: { value in
                    if let snapped = try? snapEpubLineHeight(value) { screen.editPreferences { $0.lineHeight = snapped } }
                }), valueLabel: formatEpubLineHeight(p.lineHeight), valueRange: EpubLineHeightMin...EpubLineHeightMax, steps: 10)
                AppChoiceRow("Alignment", options: EpubReaderTextAlign.allCases, selected: p.textAlign,
                    onSelected: { value in screen.editPreferences { $0.textAlign = value } }, optionLabel: epubTextAlignLabel)
            }
        }
    }
    private func step(_ direction: Int) {
        if let value = try? stepEpubFontSize(p.fontSize, direction: direction) { screen.editPreferences { $0.fontSize = value } }
    }
    private var pageSection: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            AppFormRow("Page colour", stacked: true) {
                HStack(spacing: AppLayout.actionGap) {
                    ForEach(ReaderPageColor.allCases, id: \.self) { color in
                        AppReaderColorSwatch(title: color.label, selected: p.theme == color,
                            page: color.colors.page.color, text: color.colors.text.color,
                            font: EpubFontPreview.font(p.typographyMode == .Custom ? p.fontFamily : .Serif,
                                directory: screen.fontsDirectory, size: EpubBaseTextSize) ?? AppReaderFont.serif(size: EpubBaseTextSize)) { screen.pickColor(color) }
                    }
                }
            }
            ReaderPageNumberChoiceRow(visible: screen.pageNumbersVisible, onVisibleChanged: screen.setPageNumbers, label: "Page number and chapter")
        }
    }
    private var layoutSection: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            AppChoiceRow("Pages", options: EpubPagesChoice.allCases,
                selected: epubPagesChoice(useOrientationLayoutDefault: !p.layoutModeOverride, layoutMode: p.layoutMode),
                onSelected: screen.pickPages, optionLabel: { $0.label }, supportingText: "Auto: page in portrait, spread in landscape", stacked: true)
            AppChoiceRow("Page turn", options: PageTurnStyle.allCases, selected: p.pageTurnStyle,
                onSelected: { value in screen.editPreferences { $0.pageTurnStyle = value } }, optionLabel: { $0.label }, enabled: p.layoutMode != .Scroll)
            if p.typographyMode == .Original {
                EpubPublisherSummary(labels: ["Margins", "Paragraph spacing", "Paragraph indent"])
            } else {
                spacingRow("Margins", EpubMarginSteps, p.pageMargins) { value in screen.editPreferences { $0.pageMargins = value } }
                spacingRow("Paragraph spacing", EpubParagraphSpacingSteps, p.paragraphSpacing) { value in screen.editPreferences { $0.paragraphSpacing = value } }
                spacingRow("Paragraph indent", EpubParagraphIndentSteps, p.paragraphIndent) { value in screen.editPreferences { $0.paragraphIndent = value } }
            }
        }
    }
    @ViewBuilder private func spacingRow(_ label: String, _ steps: [EpubStep], _ value: Double, _ selected: @escaping (Double) -> Void) -> some View {
        if let nearest = try? steps.nearest(value) {
            AppChoiceRow(label, options: steps, selected: nearest, onSelected: { selected($0.value) }, optionLabel: { $0.label }, stacked: true)
        }
    }
}
