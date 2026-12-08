import SwiftUI

public struct AppDivider: View {
    @Environment(\.appTheme) private var theme
    public var thickness: CGFloat
    public var color: AppColorToken
    public var alpha: Double
    public init(thickness: CGFloat = AppLayout.hairline, color: AppColorToken = .outlineVariant, alpha: Double = 1) {
        self.thickness = thickness; self.color = color; self.alpha = alpha
    }
    public var body: some View { Rectangle().fill(theme.colors[color].color.opacity(alpha)).frame(height: thickness).accessibilityHidden(true) }
}
#Preview { KitPreview { AppDivider(); AppDivider(alpha: AppLayout.dividerAlpha) } }
