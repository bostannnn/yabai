import SwiftUI

public struct AppSegmentedRow<Content: View>: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.loopSheet) private var sheet
    @Environment(\.appTheme) private var theme
    @Environment(\.appTypeScale) private var scale
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        let layout = scale > 1
            ? AnyLayout(VStackLayout(spacing: AppLayout.tinyGap))
            : AnyLayout(HStackLayout(spacing: AppLayout.tinyGap))
        layout { content }.padding(AppLayout.smallGap)
            .background(sheet ? colors.soft : theme.colors[.surfaceContainerLow].color,
                        in: RoundedRectangle(cornerRadius: sheet ? 22 : DesignTokens.Radius.radiusControl))
            .accessibilityElement(children: .contain)
    }
}
public struct AppSegment: View {
    @Environment(\.loopColors) private var colors
    let loop: Bool
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appTypeScale) private var scale
    let label: String; let selected: Bool; let enabled: Bool; let icon: AppIcons?; let iconContent: AnyView?; let onClick: () -> Void
    public init(_ label: String, selected: Bool, enabled: Bool = true, loop: Bool = true, icon: AppIcons? = nil, iconContent: AnyView? = nil, onClick: @escaping () -> Void) {
        self.loop = loop
        self.label = label; self.selected = selected; self.enabled = enabled; self.icon = icon; self.iconContent = iconContent; self.onClick = onClick
    }
    public var body: some View {
        let selectedInk = loop ? colors.action : theme.colors[.onSurfaceSelected].color
        let fill = loop ? colors.wash : theme.colors[.surfaceSelected].color
        let shape = RoundedRectangle(cornerRadius: loop ? 18 : DesignTokens.Radius.radiusInner)
        Button(action: onClick) {
            HStack(spacing: AppLayout.countGap) {
                if let iconContent { iconContent } else if let icon { LoopControlGlyph(icon: icon, size: AppLayout.smallIcon) }
                Text(label).appTextStyle(AppTypography.chip).lineLimit(scale > 1 ? nil : 1)
            }.padding(.horizontal, AppLayout.controlInset).frame(maxWidth: .infinity).frame(minHeight: AppLayout.chipHeight)
                .foregroundStyle(selected ? selectedInk : theme.colors[.onSurfaceVariant].color)
                .background(selected ? fill : Color.clear, in: shape)
                .overlay { if loop && selected { shape.strokeBorder(colors.edge) } }
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
            .accessibilityAddTraits(selected ? .isSelected : []).animation(reduceMotion ? nil : AppMotion.effects, value: selected)
    }
}
#Preview { KitPreview { AppSegmentedRow { AppSegment("Month", selected: true) {}; AppSegment("Year", selected: false) {} }; AppSegmentedRow { AppSegment("Small", selected: false) {}; AppSegment("Medium", selected: true) {}; AppSegment("Large", selected: false, enabled: false) {} } } }
