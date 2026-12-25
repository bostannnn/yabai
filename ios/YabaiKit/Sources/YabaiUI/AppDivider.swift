import SwiftUI

public struct AppDivider: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    public var thickness: CGFloat
    public var color: AppColorToken
    public var alpha: Double
    public init(thickness: CGFloat = AppLayout.hairline, color: AppColorToken = .outlineVariant, alpha: Double = 1) {
        self.thickness = thickness; self.color = color; self.alpha = alpha
    }
    static func hairline(_ colors: LoopColors, contrast: ColorSchemeContrast) -> Color {
        contrast == .increased ? colors.onBackground.opacity(0.75) : colors.hair
    }
    public var body: some View {
        let ink = color == .outlineVariant ? Self.hairline(colors, contrast: contrast) : theme.colors[color].color
        Rectangle().fill(ink.opacity(alpha)).frame(height: thickness).accessibilityHidden(true)
    }
}
#Preview { KitPreview { AppDivider(); AppDivider(color: .primary) } }
