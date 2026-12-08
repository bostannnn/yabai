import SwiftUI

/// Shape interpolation uses the shorter side, exactly like PillToSquareCorner in Kotlin.
struct AppPressShape: Shape {
    var fraction: CGFloat
    var animatableData: CGFloat { get { fraction } set { fraction = newValue } }
    func path(in rect: CGRect) -> Path {
        let pill = min(rect.width, rect.height) / 2
        let radius = pill + (min(pill, AppMotion.pressedCornerRadius) - pill) * fraction
        return RoundedRectangle(cornerRadius: radius).path(in: rect)
    }
}
public struct AppPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appTheme) private var theme
    public var container: AppColorToken?
    public var foreground: AppColorToken?
    public var containerColor: Color?
    public var contentColor: Color?
    public var morphPill: Bool
    public init(container: AppColorToken? = nil, foreground: AppColorToken? = nil, morphPill: Bool = false,
                containerColor: Color? = nil, contentColor: Color? = nil) {
        self.containerColor = containerColor; self.contentColor = contentColor
        self.container = container; self.foreground = foreground; self.morphPill = morphPill
    }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(AppForegroundColor(color: contentColor ?? foreground.map { theme.colors[$0].color }))
            .background {
                if let color = containerColor ?? container.map({ theme.colors[$0].color }) {
                    AppPressShape(fraction: morphPill && configuration.isPressed ? 1 : 0).fill(color)
                }
            }
            .contentShape(AppPressShape(fraction: 0))
            .scaleEffect(configuration.isPressed ? AppMotion.pressedScale : 1)
            .opacity(enabled ? 1 : AppLayout.disabledAlpha)
            .animation(reduceMotion ? nil : AppMotion.spatialFast, value: configuration.isPressed)
    }
}
#Preview { KitPreview { AppButton("Press") {}; AppButton("Disabled", enabled: false) {} } }

/// A nil override keeps the enclosing foreground style, including non-colour styles.
struct AppForegroundColor: ViewModifier {
    let color: Color?
    @ViewBuilder func body(content: Content) -> some View {
        if let color { content.foregroundStyle(color) }
        else { content }
    }
}
