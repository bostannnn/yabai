import FeatureReaderCore
import SwiftUI
import YabaiUI

struct EpubPreferencesPaneContent: View {
    let screen: EpubReaderScreenState
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.loopColors) private var colors
    private var p: EpubReaderPreferences { screen.preferences }
    var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            if screen.panels.fontPickerOpen {
                AppPanelHeader("Font", onBack: { screen.panels.fontPickerOpen = false }, onClose: screen.panels.close,
                               closeIdentifier: EpubPreferencesSheetTag + "-close").environment(\.loopSheet, true)
                ScrollView { EpubFontPicker(screen: screen).padding(.horizontal, LoopControlType.inset).padding(.bottom, AppLayout.inset) }
                    .appSheetScrollContent()
            } else {
                AppPanelHeader("Reading settings", actions: {
                    EpubSettingsDone(action: screen.panels.close).accessibilityIdentifier(EpubPreferencesSheetTag + "-close")
                }).environment(\.loopSheet, true)
                ViewThatFits(in: .horizontal) {
                    tabs
                    ScrollView(.horizontal, showsIndicators: false) { tabs.fixedSize(horizontal: true, vertical: false) }
                }.loopReaderTabs().padding(.horizontal, LoopControlType.inset)
                AppDivider().padding(.horizontal, LoopControlType.inset)
                ScrollView {
                    VStack(spacing: ReaderChromeDefaults.noGap) {
                        switch screen.panels.selectedTab {
                        case .Text: textSection
                        case .Spacing: spacingSection
                        case .Page: pageSection
                        case .Layout: EpubLayoutControls(screen: screen)
                        }
                    }.padding(.bottom, AppLayout.gridGap)
                }.appSheetScrollContent()
                    .scrollBounceBehavior(.basedOnSize)
                    .id(screen.panels.selectedTab)
            }
        }.animation(reduced ? nil : AppMotion.spatial, value: screen.panels.fontPickerOpen)
    }
    private var tabs: some View {
        HStack(spacing: AppLayout.headingGap) {
            ForEach(EpubPreferencesTab.allCases, id: \.self) { tab in
                if tab != .Text { Spacer(minLength: AppLayout.headingGap) }
                LoopViewTab(tab.label, selected: screen.panels.selectedTab == tab) {
                    screen.panels.selectedTab = tab
                }.fixedSize()
            }
        }
    }

    private var textSection: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: AppLayout.controlInset))
            layout {
                ForEach(EpubTypographyMode.allCases, id: \.self) { mode in
                    LoopTypeSource(epubTypographyModeLabel(mode), selected: mode == p.typographyMode) {
                        screen.editPreferences { $0.typographyMode = mode }
                    }
                }
            }
            if p.typographyMode == .Original {
                publisherHint
            } else {
                customControls
            }
        }
        .padding(.horizontal, LoopControlType.inset)
        .padding(.top, AppLayout.headingGap)
    }

    private var publisherHint: some View {
        Text("The publisher sets the typeface, size and line height. Choose Custom to adjust them for this book.")
            .loopText(LoopControlType.hint).foregroundStyle(colors.muted)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, LoopReaderTypography.sectionGap)
    }

    private var customControls: some View {
        VStack(alignment: .leading, spacing: AppLayout.countGap) {
            AppCoverButton("Font, " + p.fontFamily.label, action: { screen.panels.fontPickerOpen = true }) {
                HStack(spacing: AppLayout.headingGap) {
                    Text("Font").loopText(LoopReaderTypography.row)
                    Spacer()
                    Text(p.fontFamily.label).font(EpubFontPreview.font(p.fontFamily, directory: screen.fontsDirectory,
                        size: LoopReaderTypography.fontName)).foregroundStyle(colors.action)
                    LoopGlyph("right", size: AppLayout.smallIcon).foregroundStyle(colors.action)
                }.frame(minHeight: LoopReaderTypography.fontRow)
                    .overlay(alignment: .top) { AppDivider() }
                    .overlay(alignment: .bottom) { AppDivider() }
            }
            .padding(.top, AppLayout.smallGap)
            .padding(.bottom, AppLayout.headingGap)
            LoopReaderSlider("Text size", valueLabel: formatEpubFontSizeValue(p.fontSize),
                value: Binding(get: { p.fontSize }, set: { changeSize($0, direction: 0) }),
                range: EpubFontSizeMin...EpubFontSizeMax, steps: EpubFontSizeSliderSteps) {
                    changeSize(p.fontSize, direction: $0)
                }
            LoopReaderSlider("Line height", valueLabel: formatEpubLineHeight(p.lineHeight),
                value: Binding(get: { p.lineHeight }, set: changeHeight),
                range: EpubLineHeightMin...EpubLineHeightMax, steps: EpubLineHeightSliderSteps) {
                    changeHeight(p.lineHeight + Double($0) / 20)
                }
            heading("Alignment").padding(.top, AppLayout.headingGap)
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
            layout {
                ForEach(EpubReaderTextAlign.allCases, id: \.self) { align in
                    LoopGraphicChoice(epubTextAlignLabel(align), selected: p.textAlign == align, action: {
                        screen.editPreferences { $0.textAlign = align }
                    }) {
                        LoopGlyph(align == .Default ? "autoY" : align == .Start ? "alignY" : "justifyY", size: AppLayout.smallIcon)
                    }
                }
            }
        }
    }

    private func changeSize(_ raw: Double, direction: Int) {
        if let size = try? stepEpubFontSize(raw, direction: direction), size != p.fontSize {
            screen.editPreferences { $0.fontSize = size }
        }
    }

    private func changeHeight(_ raw: Double) {
        if let height = try? snapEpubLineHeight(raw), height != p.lineHeight {
            screen.editPreferences { $0.lineHeight = height }
        }
    }

    private var pageSection: some View {
        VStack(spacing: AppLayout.headingGap) {
            let count = type >= .xxLarge ? 3 : 5
            let column = GridItem(.flexible(), spacing: AppLayout.headingGap)
            LazyVGrid(columns: Array(repeating: column, count: count), spacing: AppLayout.headingGap) {
                ForEach(ReaderPageColor.allCases, id: \.self) { paper in
                    LoopPaperSample(paper, selected: p.theme == paper) { screen.pickColor(paper) }
                }
            }
            HStack {
                Text("Hide page numbers").loopText(LoopControlType.row).accessibilityHidden(true)
                Spacer()
                AppSwitch(checked: !screen.pageNumbersVisible, label: "Hide page numbers") { screen.setPageNumbers(!$0) }
            }
        }
        .padding(.horizontal, LoopControlType.inset)
        .padding(.top, LoopReaderTypography.sectionGap)
    }

    private var spacingSection: some View {
        VStack(alignment: .leading, spacing: AppLayout.gridGap) {
            if p.typographyMode == .Original {
                publisherHint
                AppCoverButton("Use Custom", action: { screen.editPreferences { $0.typographyMode = .Custom } }) {
                    Text("Use Custom").loopText(LoopControlType.row).foregroundStyle(colors.action).frame(minHeight: AppLayout.menuItemHeight)
                }
            } else {
                heading("Margins")
                EpubMarginRow(value: p.pageMargins) { value in screen.editPreferences { $0.pageMargins = value } }
                heading("Paragraph spacing").padding(.top, AppLayout.countGap)
                spacingRow([EpubParagraphSpacingSteps[1], EpubParagraphSpacingSteps[0]] + EpubParagraphSpacingSteps.dropFirst(2),
                           p.paragraphSpacing, label: { $0.label }) { value in screen.editPreferences { $0.paragraphSpacing = value } }
                heading("First line indent · em").padding(.top, AppLayout.countGap)
                spacingRow(EpubParagraphIndentSteps, p.paragraphIndent, label: { String(Int($0.value)) }) { value in
                    screen.editPreferences { $0.paragraphIndent = value }
                }
            }
        }
        .padding(.horizontal, LoopControlType.inset)
        .padding(.top, AppLayout.inset)
    }

    private func heading(_ title: String) -> some View {
        Text(title).loopText(LoopControlType.label).foregroundStyle(colors.muted).accessibilityAddTraits(.isHeader)
    }

    private func spacingRow(_ steps: [EpubStep], _ value: Double, label: @escaping (EpubStep) -> String,
                            onSelect: @escaping (Double) -> Void) -> some View {
        AppSegmentedRow {
            ForEach(steps, id: \.self) { step in
                AppSegment(label(step), selected: step.value == value) { onSelect(step.value) }
            }
        }.environment(\.loopSheet, true)
    }
}

private struct EpubMarginRow: View {
    @Environment(\.dynamicTypeSize) private var type
    let value: Double
    let onSelected: (Double) -> Void

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
        layout {
            ForEach([EpubMarginSteps[1], EpubMarginSteps[0], EpubMarginSteps[2]], id: \.self) { step in
                let inset = step.value == 1 ? 10 : step.value < 1 ? 5 : 15
                let drawing = "M2 3H44V33H2Z" + [9, 15, 21, 27].map { "M\(inset) \($0)H\(46 - inset)" }.joined()
                EpubDiagramOption(label: step.label, drawing: drawing, selected: value == step.value) { onSelected(step.value) }
            }
        }
    }
}

struct EpubSettingsDone: View {
    @Environment(\.loopColors) private var colors
    let action: () -> Void
    var body: some View {
        AppCoverButton("Done", action: action) {
            HStack(spacing: AppLayout.countGap) {
                Text("Done").loopText(LoopControlType.headerLink)
                LoopGlyph("check", size: AppLayout.smallIcon)
            }.frame(minHeight: AppLayout.menuItemHeight).foregroundStyle(colors.action)
        }
    }
}
