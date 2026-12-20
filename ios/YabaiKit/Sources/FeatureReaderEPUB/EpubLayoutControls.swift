import FeatureReaderCore
import SwiftUI
import YabaiUI

/// The diagrams use the Layout artwork's 46 × 36 view box.
private extension EpubPagesChoice {
    var drawing: String {
        switch self {
        case .Auto: "M12 4H34V32H12ZM17 24L23 11L29 24M19 20H27"
        case .Scroll: "M12 1V13H34V1M12 35V23H34V35M23 7V28M19 24L23 28L27 24"
        case .Page: "M12 4H34V32H12ZM17 11H29M17 16H29M17 21H25"
        case .Spread: "M4 5H42V31H4ZM23 5V31M9 12H18M9 17H18M28 12H37M28 17H37"
        }
    }
}

struct EpubLayoutControls: View {
    let screen: EpubReaderScreenState
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    private var selected: EpubPagesChoice {
        epubPagesChoice(useOrientationLayoutDefault: !screen.preferences.layoutModeOverride,
                        layoutMode: screen.preferences.layoutMode)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.inset) {
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                heading("Pages")
                let count = type >= .xxxLarge ? 2 : 4
                let column = GridItem(.flexible(), spacing: AppLayout.headingGap)
                LazyVGrid(columns: Array(repeating: column, count: count), spacing: AppLayout.headingGap) {
                    ForEach(EpubPagesChoice.allCases, id: \.self) { choice in
                        pageOption(choice)
                    }
                }
            }
            if selected == .Scroll {
                Text("Scroll through chapters without page turns.")
                    .loopText(LoopControlType.hint).foregroundStyle(colors.muted)
            } else {
                VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                    heading("Page turn")
                    let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
                        : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
                    layout {
                        ForEach(PageTurnStyle.allCases, id: \.self) { turn in
                            let active = turn == screen.preferences.pageTurnStyle
                            AppCoverButton(turn.label, action: { screen.editPreferences { $0.pageTurnStyle = turn } }) {
                                HStack(spacing: AppLayout.countGap) {
                                    LoopGlyph(turn == .Slide ? "slideY" : "curlY", size: AppLayout.smallIcon)
                                    Text(turn.label).loopText(LoopControlType.label)
                                }
                                .frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize)
                                .foregroundStyle(active ? colors.action : colors.onBackground)
                                .background(EpubOptionBackground(active: active, turn: true))
                            }.accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .padding(.horizontal, LoopControlType.inset)
        .padding(.top, AppLayout.inset)
    }

    private func heading(_ label: String) -> some View {
        Text(label).loopText(LoopControlType.label).foregroundStyle(colors.muted)
            .accessibilityAddTraits(.isHeader)
    }

    private func pageOption(_ choice: EpubPagesChoice) -> some View {
        let active = choice == selected
        return EpubDiagramOption(label: choice.label, drawing: choice.drawing, selected: active) { screen.pickPages(choice) }
        .accessibilityIdentifier("epub-layout-" + choice.rawValue.lowercased())
        .accessibilityHint(choice == .Auto ? "Two pages on a landscape tablet, one page otherwise." : "")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

}

struct EpubDiagramOption: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let drawing: String
    let selected: Bool
    let action: () -> Void
    var body: some View {
        AppCoverButton(label, action: action) {
            VStack(spacing: AppLayout.countGap) {
                if let path = try? SVGPathParser.parse(drawing) {
                    path.applying(CGAffineTransform(scaleX: 42 / 46, y: 34 / 36))
                        .stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                        .frame(width: 42, height: 34).accessibilityHidden(true)
                }
                Text(label).loopText(LoopControlType.caption.adjusted(weight: 690))
            }
            .foregroundStyle(selected ? colors.action : colors.muted)
            .padding(.vertical, AppLayout.headingGap)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(EpubOptionBackground(active: selected, turn: false))
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct EpubOptionBackground: View {
    @Environment(\.loopColors) private var colors
    let active: Bool
    let turn: Bool
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
        shape.fill(active ? colors.wash : colors.soft.opacity(turn ? 1 : 0))
            .overlay {
                if active || colors.highContrast {
                    shape.strokeBorder(active ? colors.edge : colors.hair, lineWidth: colors.highContrast ? 2 : 1)
                }
            }
    }
}
