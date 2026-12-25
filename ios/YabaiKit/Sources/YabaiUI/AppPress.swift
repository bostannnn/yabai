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
/// Physical keyboard equivalents for views that need exclusive tap and hold gestures.
struct AppGestureKeys: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    let activate: () -> Void
    let alternate: (() -> Void)?

    func body(content: Content) -> some View {
        content.focusable(enabled)
            .onKeyPress(keys: [.return, .space], phases: .down) { press in
                guard enabled, press.modifiers.isDisjoint(with: [.command, .option, .control]) else { return .ignored }
                if press.modifiers.contains(.shift) {
                    guard let alternate else { return .ignored }
                    alternate()
                } else {
                    activate()
                }
                return .handled
            }
    }
}

extension LoopColors {
    var disabledAction: Color { background.mix(with: onBackground, by: 0.10, in: .device) }
    var onDisabledAction: Color { background.mix(with: onBackground, by: 0.68, in: .device) }
}

public struct AppPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appTheme) private var theme
    @Environment(\.loopSheet) private var sheet
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    public var container: AppColorToken?
    public var foreground: AppColorToken?
    public var containerColor: Color?
    public var contentColor: Color?
    var minimumTouch: CGFloat?
    public var morphPill: Bool
    public init(minimumTouch: CGFloat? = nil, container: AppColorToken? = nil, foreground: AppColorToken? = nil, morphPill: Bool = false,
                containerColor: Color? = nil, contentColor: Color? = nil) {
        self.minimumTouch = minimumTouch
        self.containerColor = containerColor; self.contentColor = contentColor
        self.container = container; self.foreground = foreground; self.morphPill = morphPill
    }
    public func makeBody(configuration: Configuration) -> some View {
        let fill = containerColor ?? container.map { theme.colors[$0].color }
        let disabledAction = !enabled && morphPill && fill == colors.action
        let ink = contentColor ?? foreground.map { theme.colors[$0].color }
        return configuration.label
            .modifier(AppForegroundColor(color: disabledAction ? colors.onDisabledAction : ink))
            .background {
                if let color = disabledAction ? colors.disabledAction : fill {
                    let shape = AppPressShape(fraction: morphPill && !reduceMotion && configuration.isPressed ? 1 : 0)
                    if sheet && morphPill && enabled && color == colors.action
                        && theme.id != .oled && !colors.highContrast && contrast != .increased {
                        shape.fill(color.shadow(.inner(color: .white.opacity(0.20), radius: 0, y: 1)))
                            .shadow(color: color.opacity(0.09), radius: 12, y: 6)
                    } else { shape.fill(color) }
                }
            }
            .frame(minWidth: minimumTouch, minHeight: minimumTouch)
            .contentShape(AppPressShape(fraction: 0))
            .scaleEffect(configuration.isPressed && !reduceMotion ? AppMotion.pressedScale : 1)
            .opacity(enabled ? (reduceMotion && configuration.isPressed ? 0.72 : 1) : (disabledAction ? 1 : AppLayout.disabledAlpha))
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
