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
                ReaderChoiceLabel("Pages")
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
                    ReaderChoiceLabel("Page turn")
                    let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
                        : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
                    layout {
                        ForEach(PageTurnStyle.allCases, id: \.self) { turn in
                            ReaderIconOption(label: turn.label, icon: turn == .Slide ? "slideY" : "curlY",
                                             selected: turn == screen.preferences.pageTurnStyle) {
                                screen.editPreferences { $0.pageTurnStyle = turn }
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, LoopControlType.inset)
        .padding(.top, AppLayout.inset)
    }

    private func pageOption(_ choice: EpubPagesChoice) -> some View {
        let active = choice == selected
        return ReaderDiagramOption(label: choice.label, drawing: choice.drawing, selected: active) { screen.pickPages(choice) }
        .accessibilityIdentifier("epub-layout-" + choice.rawValue.lowercased())
        .accessibilityHint(choice == .Auto ? "Two pages on a landscape tablet, one page otherwise." : "")
    }

}
