import SwiftUI

/// CSS gradient endpoints project the opposite corners onto a line through
/// the center. A fixed UnitPoint slope would change with the sheet's aspect ratio.
struct LoopGradientAxis: Equatable {
    let start, end: UnitPoint

    init(degrees: CGFloat, size: CGSize, stop: CGFloat = 1) {
        guard size.width > 0, size.height > 0 else { start = .top; end = .bottom; return }
        let angle = degrees * .pi / 180
        let dx = sin(angle), dy = -cos(angle)
        let extent = abs(dx) * size.width + abs(dy) * size.height
        let x = dx * extent / size.width, y = dy * extent / size.height
        start = UnitPoint(x: 0.5 - x / 2, y: 0.5 - y / 2)
        end = UnitPoint(x: start.x + stop * x, y: start.y + stop * y)
    }
}

struct LoopSurfaceDepth {
    let flat: Bool
    let edge: Color
    let handle: Color
    let highlight: Color
    let shadow: Color
    let radius, offset: CGFloat

    init(colors: LoopColors, oled: Bool, increasedContrast: Bool, readerPhone: Bool) {
        let strong = increasedContrast || colors.highContrast
        flat = strong || oled
        edge = colors.onBackground.opacity(strong ? 0.75 : (oled ? 0.18 : 0.11))
        handle = colors.onBackground.opacity(strong ? 0.75 : 0.23)
        highlight = flat ? .clear : (readerPhone ? colors.hair : .white.opacity(11.0 / 255))
        shadow = flat ? .clear : Color.black.opacity(readerPhone ? 2.0 / 15 : 5.0 / 15)
        // CSS blur lengths correspond to twice the Gaussian radius.
        radius = flat ? 0 : (readerPhone ? 27 : 32)
        offset = readerPhone ? -16 : 12
    }
}

package struct LoopPanelFill: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    private let tabs: Bool

    package init(tabs: Bool = false) { self.tabs = tabs }

    package var body: some View {
        if theme.id == .oled {
            colors.surfaceContainer
        } else if colors.highContrast || contrast == .increased {
            colors.raised
        } else {
            // Composite the raised tint over the opaque palette background.
            // Neither layer samples the book or the presenting window.
            GeometryReader { proxy in
                let axis = LoopGradientAxis(degrees: tabs ? 167 : 168, size: proxy.size, stop: tabs ? 1 : 0.46)
                LinearGradient(colors: [colors.raised.opacity(tabs ? 0.45 : 0.70), colors.raised.opacity(0)],
                               startPoint: axis.start, endPoint: axis.end)
                    .background(colors.background)
            }
        }
    }
}

private struct LoopDockedPanel: ViewModifier {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let strong = colors.highContrast || contrast == .increased
        content.background(strong || theme.id == .oled ? colors.raised : theme.colors.surface.color)
            .overlay {
                Rectangle().strokeBorder(strong ? colors.onBackground.opacity(0.75) : colors.hair)
                    .allowsHitTesting(false)
            }
    }
}

package extension View {
    func loopDockedPanel() -> some View { modifier(LoopDockedPanel()) }

    func loopReaderTabs() -> some View {
        background { LoopPanelFill(tabs: true).allowsHitTesting(false) }
    }
}
