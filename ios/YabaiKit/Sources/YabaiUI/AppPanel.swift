import SwiftUI

public struct AppPanel<Content: View>: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var loop
    let color: AppColorToken?; let contentColor: AppColorToken; let radius: CGFloat; let border: AppColorToken?
    let onClick: (() -> Void)?; let enabled: Bool; let content: Content
    public init(color: AppColorToken? = nil, contentColor: AppColorToken = .onSurface,
                radius: CGFloat = DesignTokens.Radius.radiusContainer, border: AppColorToken? = nil,
                enabled: Bool = true, onClick: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.color = color; self.contentColor = contentColor; self.radius = radius; self.border = border
        self.enabled = enabled; self.onClick = onClick; self.content = content()
    }
    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) { content }.appContentColor(theme.colors[contentColor].color)
            .background(color.map { theme.colors[$0].color } ?? loop.soft, in: RoundedRectangle(cornerRadius: radius))
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay { if let border { RoundedRectangle(cornerRadius: radius).strokeBorder(theme.colors[border].color, lineWidth: AppLayout.hairline) } }
    }
    public var body: some View {
        Group { if let onClick { Button(action: onClick) { panel }.buttonStyle(.plain).disabled(!enabled) } else { panel } }
    }
}
public struct AppBackground<Content: View>: View {
    @Environment(\.appTheme) private var theme
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        content.appContentColor(theme.colors[.onBackground].color)
            .background { theme.colors[.appBackground].color.overlay { AppGround() }.ignoresSafeArea() }
    }
}
public struct AppBadge<Content: View>: View {
    let content: Content; let color: AppColorToken; let contentColor: AppColorToken
    public init(color: AppColorToken = .surfaceSelected, contentColor: AppColorToken = .onSurfaceSelected, @ViewBuilder content: () -> Content) {
        self.content = content(); self.color = color; self.contentColor = contentColor
    }
    public var body: some View { AppPanel(color: color, contentColor: contentColor, radius: DesignTokens.Radius.radiusControl) { content } }
}
#Preview { KitPreview { AppPanel { Text("A grouped panel").padding(AppLayout.inset) }; AppBadge { Text("12").padding(AppLayout.headingGap) }; AppPanel(onClick: {}) { Text("Open").padding(AppLayout.inset) } } }
