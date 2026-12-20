import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubPreferencesPaneContent: View {
    let screen: EpubReaderScreenState
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var p: EpubReaderPreferences { screen.preferences }
    var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            if screen.panels.fontPickerOpen {
                AppPanelHeader("Font", onBack: { screen.panels.fontPickerOpen = false }, onClose: screen.panels.close,
                               closeIdentifier: EpubPreferencesSheetTag + "-close").environment(\.loopSheet, true)
                ScrollView { EpubFontPicker(screen: screen).padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.inset) }
                    .appSheetScrollContent()
            } else {
                AppPanelHeader("Reading settings", onClose: screen.panels.close, closeIdentifier: EpubPreferencesSheetTag + "-close").environment(\.loopSheet, true)
                ViewThatFits(in: .horizontal) {
                    tabs.fixedSize(horizontal: true, vertical: false)
                    ScrollView(.horizontal, showsIndicators: false) { tabs }
                }.padding(.horizontal, AppLayout.inset)
                ScrollView {
                    VStack(spacing: ReaderChromeDefaults.noGap) {
                        switch screen.panels.selectedTab {
                        case .Text: textSection
                        case .Spacing: spacingSection
                        case .Page: pageSection
                        case .Layout: layoutSection
                        }
                    }.padding(.bottom, AppLayout.gridGap)
                }.appSheetScrollContent()
                    .scrollBounceBehavior(.basedOnSize)
                    .id(screen.panels.selectedTab)
            }
        }.animation(reduced ? nil : AppMotion.spatial, value: screen.panels.fontPickerOpen)
    }
    private var tabs: some View {
        HStack(spacing: AppLayout.inset) {
            ForEach(EpubPreferencesTab.allCases, id: \.self) { tab in
                LoopViewTab(tab.label, selected: screen.panels.selectedTab == tab) {
                    screen.panels.selectedTab = tab
                }
            }
        }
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
                AppSliderRow("Text size", value: Binding(get: { p.fontSize }, set: { value in
                    if let size = try? stepEpubFontSize(value, direction: 0) { screen.editPreferences { $0.fontSize = size } }
                }), valueLabel: formatEpubFontSizeValue(p.fontSize), valueRange: EpubFontSizeMin...EpubFontSizeMax,
                    steps: EpubFontSizeSliderSteps, onStep: step)
                AppSliderRow("Line height", value: Binding(get: { p.lineHeight }, set: { value in
                    if let snapped = try? snapEpubLineHeight(value) { screen.editPreferences { $0.lineHeight = snapped } }
                }), valueLabel: formatEpubLineHeight(p.lineHeight), valueRange: EpubLineHeightMin...EpubLineHeightMax, steps: 10,
                    onStep: { direction in
                        if let height = try? snapEpubLineHeight(p.lineHeight + Double(direction) / 10) {
                            screen.editPreferences { $0.lineHeight = height }
                        }
                    })
                AppChoiceRow("Alignment", options: EpubReaderTextAlign.allCases, selected: p.textAlign,
                    onSelected: { value in screen.editPreferences { $0.textAlign = value } }, optionLabel: epubTextAlignLabel, stacked: true)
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
        }
    }

    private var spacingSection: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            if p.typographyMode == .Original {
                EpubPublisherSummary(labels: ["Margins", "Paragraph spacing", "Paragraph indent"])
            } else {
                EpubMarginRow(value: p.pageMargins) { value in screen.editPreferences { $0.pageMargins = value } }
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

private struct EpubMarginRow: View {
    @Environment(\.loopColors) private var colors
    let value: Double
    let onSelected: (Double) -> Void

    var body: some View {
        AppFormRow("Margins", stacked: true) {
            HStack(spacing: AppLayout.headingGap) {
                ForEach(EpubMarginSteps, id: \.self) { step in
                    let selected = (try? EpubMarginSteps.nearest(value)) == step
                    let ink = selected ? colors.action : colors.muted
                    AppButton(kind: .tonal, height: AppLayout.menuSupportingHeight + AppLayout.controlInset,
                              horizontalPadding: AppLayout.smallGap, containerColor: selected ? colors.wash : colors.hair,
                              contentColor: ink, action: { onSelected(step.value) }) {
                        VStack(spacing: AppLayout.smallGap) {
                            Canvas { context, size in
                                let inset = size.width * (0.05 + 0.1 * CGFloat(step.value))
                                var lines = Path(CGRect(origin: .zero, size: size))
                                for line in 1...4 {
                                    let y = size.height * CGFloat(line) / 5
                                    lines.move(to: CGPoint(x: inset, y: y))
                                    lines.addLine(to: CGPoint(x: size.width - inset, y: y))
                                }
                                context.stroke(lines, with: .color(ink), lineWidth: AppLayout.hairline)
                            }.frame(width: AppLayout.gridGap * 2, height: AppLayout.gridGap + AppLayout.headingGap)
                            .accessibilityHidden(true)
                            Text(step.label).loopText(LoopType.caption).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }.environment(\.appButtonFullWidth, true)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }
}
