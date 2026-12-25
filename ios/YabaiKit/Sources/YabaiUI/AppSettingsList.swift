import SwiftUI

public enum AppSettingsDefaults {
    public static let horizontalPadding = AppLayout.inset
    public static let rowMinHeight = AppLayout.rowHeight
    public static let sheetValueHeight: CGFloat = 52
    public static let rowInset: CGFloat = 0
    static let rowReach = AppLayout.headingGap
    static func inset(inGroup: Bool) -> CGFloat { inGroup ? rowInset : horizontalPadding }
    public static let iconSize = AppLayout.settingsIcon
    public static let chevronSize = AppLayout.smallIcon
    public static let iconGap = AppLayout.gridGap
    public static let handleOverhang = (AppLayout.iconButtonSize - iconSize) / 2
    public static let dividerInset = horizontalPadding + iconSize + iconGap
    public static let dividerInsetNoIcon = horizontalPadding
}

private extension EnvironmentValues {
    @Entry var settingsRowsOnGround = false
}

private struct SettingsRowInset: ViewModifier {
    @Environment(\.settingsRowsOnGround) private var onGround
    func body(content: Content) -> some View {
        content.padding(.horizontal, AppSettingsDefaults.inset(inGroup: onGround))
    }
}

package extension View {
    func appSettingsRowsOnGround() -> some View { environment(\.settingsRowsOnGround, true) }
    func appSettingsRowInset() -> some View { modifier(SettingsRowInset()) }
}

public struct AppSettingsGroup<Content: View>: View {
    let label: String?; let content: Content
    public init(label: String? = nil, @ViewBuilder content: () -> Content) { self.label = label; self.content = content() }
    public var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            if let label { AppGroupLabel(label) }
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.settingsRowsOnGround, true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
public struct AppGroupLabel: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var loop
    let text: String; let count: String?
    public init(_ text: String, count: String? = nil) { self.text = text; self.count = count }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppLayout.headingGap) {
            Text(text).appTextStyle(DesignTokens.Typography.groupLabel).foregroundStyle(theme.kind == .character ? theme.colors[.labelAccent].color : loop.muted)
            if let count { Text(count).appTextStyle(DesignTokens.Typography.groupLabel.adjusted(weight: AppWeight.supporting)).foregroundStyle(loop.muted) }
        }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}
public struct AppSettingsRow<Supporting: View, Trailing: View, Leading: View>: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appTypeScale) private var scale
    @Environment(\.settingsRowsOnGround) private var onGround
    let title: String; let supporting: String?; let icon: AppIcons?; let value: String?
    let onClick: (() -> Void)?; let enabled: Bool; let selected: Bool; let showChevron: Bool
    let supportingColor: Color?; let supportingIcon: AppIcons?; let supportingTone: AppStatusTone?; let iconTint: Color?
    let insetOverride: CGFloat?
    let glyph: String?
    let sheetValue: Bool
    let buttonLabel: String?
    let supportingContent: Supporting; let trailing: Trailing; let leading: Leading
    public init(_ title: String, supporting: String? = nil, icon: AppIcons? = nil, glyph: String? = nil, value: String? = nil,
                onClick: (() -> Void)? = nil, enabled: Bool = true, selected: Bool = false, showChevron: Bool? = nil,
                buttonLabel: String? = nil, supportingColor: Color? = nil, supportingIcon: AppIcons? = nil, supportingTone: AppStatusTone? = nil,
                iconTint: Color? = nil, horizontalInset: CGFloat? = nil, sheetValue: Bool = false,
                @ViewBuilder supportingContent: () -> Supporting = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder leading: () -> Leading = { EmptyView() }) {
        self.title = title; self.supporting = supporting; self.icon = icon; self.value = value; self.onClick = onClick
        self.enabled = enabled; self.selected = selected; self.showChevron = showChevron ?? (onClick != nil)
        self.buttonLabel = buttonLabel
        self.supportingColor = supportingColor; self.supportingIcon = supportingIcon; self.supportingTone = supportingTone
        self.iconTint = iconTint; self.insetOverride = horizontalInset; self.glyph = glyph; self.sheetValue = sheetValue
        self.supportingContent = supportingContent(); self.trailing = trailing(); self.leading = leading()
    }
    private var horizontalInset: CGFloat {
        (insetOverride ?? AppSettingsDefaults.inset(inGroup: onGround)) + (onGround ? AppSettingsDefaults.rowReach : 0)
    }
    private var trailingInset: CGFloat {
        if onGround { return horizontalInset }
        return showChevron ? AppLayout.controlInset : max(0, horizontalInset - AppLayout.smallGap)
    }
    private var secondary: Color { selected ? loop.mutedOnWash : loop.muted }
    private var iconColor: Color {
        selected ? loop.onWash : iconTint ?? (showChevron ? loop.action : loop.muted)
    }
    private func foreground(_ color: Color) -> Color {
        color.appReplacingAlpha(enabled ? 1 : 0.5, in: environment)
    }
    private var supportingDotColor: Color {
        switch supportingTone {
        case .good: loop.positive
        case .neutral: theme.colors[.outline].color
        case .problem: loop.alert
        case nil: .clear
        }
    }
    // A row with no accessory controls is a single keyboard and VoiceOver target.
    // Custom slots keep independent actions unless the caller supplies a single label.
    var actionLabel: String? {
        guard onClick != nil else { return nil }
        if let buttonLabel { return buttonLabel }
        guard Leading.self == EmptyView.self, Trailing.self == EmptyView.self,
              Supporting.self == EmptyView.self else { return nil }
        return [title, supporting, value].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private var row: some View {
        let shape = RoundedRectangle(cornerRadius: onGround ? AppLayout.rowRadius : 0)
        return HStack(spacing: AppSettingsDefaults.iconGap) {
            leading
            if let glyph {
                LoopGlyph(glyph, size: AppSettingsDefaults.iconSize).foregroundStyle(foreground(iconColor))
            } else if let icon {
                AppIcon(icon, size: AppSettingsDefaults.iconSize).foregroundStyle(foreground(iconColor))
            }
            VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                Text(title).appTextStyle(DesignTokens.Typography.rowTitle).foregroundStyle(foreground(selected ? loop.onWash : loop.onBackground))
                if let supporting {
                    HStack(spacing: supportingTone == nil ? 5 : AppLayout.headingGap) {
                        if let supportingTone {
                            AppStatusDot(tone: supportingTone, color: foreground(supportingDotColor))
                        }
                        if let supportingIcon { AppIcon(supportingIcon, size: 16) }
                        Text(supporting).appTextStyle(AppMaterialTypography.bodyMedium.adjusted(size: 13, lineHeight: 19))
                    }.foregroundStyle(foreground(supportingColor ?? (supportingTone == .problem ? loop.alert : secondary)))
                }
                supportingContent
                if scale > 1 {
                    if let value { Text(value).appTextStyle(DesignTokens.Typography.bodyLarge).foregroundStyle(foreground(secondary)) }
                    trailing
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
                .animation(reduceMotion ? nil : AppMotion.spatial) { $0 }
            if scale <= 1 {
                if let value { Text(value).appTextStyle(DesignTokens.Typography.bodyLarge).foregroundStyle(foreground(secondary)).lineLimit(1) }
                trailing
            }
            if showChevron { AppIcon(.NavigateNext, size: AppSettingsDefaults.chevronSize).foregroundStyle(foreground(secondary)) }
        }
            .padding(.leading, Leading.self == EmptyView.self ? horizontalInset : max(0, horizontalInset - AppSettingsDefaults.handleOverhang))
            .padding(.trailing, trailingInset)
            .padding(.vertical, AppLayout.controlInset)
            .frame(minHeight: sheetValue ? AppSettingsDefaults.sheetValueHeight : AppSettingsDefaults.rowMinHeight)
            .background(selected ? loop.wash : Color.clear)
            .clipShape(shape)
            .overlay {
                if selected && loop.highContrast {
                    shape.strokeBorder(loop.edge, lineWidth: AppLayout.hairline).allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .padding(.horizontal, onGround ? -AppSettingsDefaults.rowReach : 0)
    }
    public var body: some View {
        if let actionLabel, let onClick {
            Button(action: onClick) { row.accessibilityHidden(true) }
                .buttonStyle(.plain).disabled(!enabled)
                .accessibilityLabel(actionLabel)
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            // A gesture leaves independent controls in the trailing/leading slots independently operable.
            row.modifier(AppOptionalRowAction(onClick: enabled ? onClick : nil))
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .animation(reduceMotion ? nil : AppMotion.spatial, value: supporting)
        }
    }
}
public struct AppSettingsRowDivider: View {
    @Environment(\.settingsRowsOnGround) private var onGround
    let inset: CGFloat
    public init(inset: CGFloat = AppSettingsDefaults.dividerInset) { self.inset = inset }
    public var body: some View {
        AppDivider().padding(.leading, onGround ? 0 : inset)
    }
}

/// A non-clickable row must not install a consuming no-op gesture or advertise an action.
struct AppOptionalRowAction: ViewModifier {
    let onClick: (() -> Void)?
    func body(content: Content) -> some View {
        if let onClick {
            content.onTapGesture(perform: onClick)
                .modifier(AppGestureKeys(activate: onClick, alternate: nil))
                .accessibilityAddTraits(.isButton).accessibilityAction { onClick() }
        }
        else { content }
    }
}
