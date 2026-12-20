import SwiftUI

public struct AppDivider: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopSheet) private var sheet
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    public var thickness: CGFloat
    public var color: AppColorToken
    public var alpha: Double
    public init(thickness: CGFloat = AppLayout.hairline, color: AppColorToken = .outlineVariant, alpha: Double = 1) {
        self.thickness = thickness; self.color = color; self.alpha = alpha
    }
    public var body: some View {
        let hair = contrast == .increased ? colors.onBackground.opacity(0.75) : colors.hair
        let ink = sheet && color == .outlineVariant ? hair : theme.colors[color].color
        Rectangle().fill(ink.opacity(alpha)).frame(height: thickness).accessibilityHidden(true)
    }
}
#Preview { KitPreview { AppDivider(); AppDivider(alpha: AppLayout.dividerAlpha) } }
