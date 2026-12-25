import SwiftUI

public enum AppButtonKind: Sendable { case filled, tonal, text, outlined, destructive, destructiveText }
public struct AppButton<Label: View>: View {
    let action: () -> Void
    let enabled: Bool
    private var touch: CGFloat?
    public func minimumTouchTarget() -> Self {
        var result = self
        result.touch = AppLayout.minimumTouch
        return result
    }
    let kind: AppButtonKind
    let height: CGFloat
    let horizontalPadding: CGFloat?
    let containerColor: Color?; let contentColor: Color?; let textStyle: AppTextStyle
    let label: Label
    public init(enabled: Bool = true, kind: AppButtonKind = .filled, height: CGFloat = AppLayout.buttonHeight, horizontalPadding: CGFloat? = nil,
                containerColor: Color? = nil, contentColor: Color? = nil, textStyle: AppTextStyle = DesignTokens.Typography.button,
                action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.textStyle = textStyle
        self.horizontalPadding = horizontalPadding; self.enabled = enabled; self.kind = kind; self.height = height; self.action = action; self.label = label()
    }
    public init(_ title: String, enabled: Bool = true, kind: AppButtonKind = .filled,
                height: CGFloat = AppLayout.buttonHeight, horizontalPadding: CGFloat? = nil,
                containerColor: Color? = nil, contentColor: Color? = nil, textStyle: AppTextStyle = DesignTokens.Typography.button, action: @escaping () -> Void) where Label == Text {
        self.init(enabled: enabled, kind: kind, height: height, horizontalPadding: horizontalPadding,
                  containerColor: containerColor, contentColor: contentColor, textStyle: textStyle, action: action) { Text(title) }
    }
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.appButtonFullWidth) private var fullWidth
    @Environment(\.loopSheet) private var sheet
    private var container: AppColorToken? {
        switch kind { case .filled: .primary; case .tonal: .surfaceContainerHighest; case .destructive: .error; default: nil }
    }
    private var foreground: AppColorToken {
        switch kind { case .filled: .onPrimary; case .destructive: .onError; case .destructiveText: .error
        case .text: .primary; case .outlined, .tonal: .onSurface }
    }
    public var body: some View {
        Button(action: action) {
            let content = label.appTextStyle(sheet ? (kind == .filled ? LoopControlType.action : LoopControlType.minor) : textStyle).padding(.horizontal, horizontalPadding ?? (kind == .text || kind == .destructiveText ? AppLayout.controlInset : AppLayout.dialogInset)).frame(minHeight: sheet && fullWidth ? max(52, height) : height).frame(maxWidth: fullWidth ? .infinity : nil)
                .overlay { if kind == .outlined { Capsule().stroke(theme.colors[.outline].color, lineWidth: AppLayout.hairline) } }
            if fullWidth { AppActionWidth { content } } else { content }
        }.buttonStyle(AppPress(minimumTouch: touch, container: container, foreground: foreground, morphPill: true,
            containerColor: containerColor ?? (kind == .filled ? loop.action : (sheet && kind == .tonal ? loop.soft : nil)),
            contentColor: contentColor ?? (kind == .filled ? loop.onAction : kind == .text || (sheet && kind == .tonal) ? loop.action : nil))).disabled(!enabled)
    }
}
public struct AppTonalButton<Label: View>: View {
    let containerColor: Color?; let contentColor: Color?
    let label: Label; let action: () -> Void; let enabled: Bool
    public init(enabled: Bool = true, containerColor: Color? = nil, contentColor: Color? = nil, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.containerColor = containerColor; self.contentColor = contentColor
        self.enabled = enabled; self.action = action; self.label = label()
    }
    public init(_ title: String, enabled: Bool = true, containerColor: Color? = nil, contentColor: Color? = nil, action: @escaping () -> Void) where Label == Text {
        self.init(enabled: enabled, containerColor: containerColor, contentColor: contentColor, action: action) { Text(title) }
    }
    public var body: some View { AppButton(enabled: enabled, kind: .tonal, containerColor: containerColor, contentColor: contentColor, action: action) { label } }
}
public struct AppTextButton<Label: View>: View {
    let containerColor: Color?; let contentColor: Color?
    let label: Label; let action: () -> Void; let enabled: Bool; let destructive: Bool
    public init(enabled: Bool = true, destructive: Bool = false, containerColor: Color? = nil, contentColor: Color? = nil, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.containerColor = containerColor; self.contentColor = contentColor
        self.enabled = enabled; self.destructive = destructive; self.action = action; self.label = label()
    }
    public init(_ title: String, enabled: Bool = true, destructive: Bool = false, containerColor: Color? = nil, contentColor: Color? = nil, action: @escaping () -> Void) where Label == Text {
        self.init(enabled: enabled, destructive: destructive, containerColor: containerColor, contentColor: contentColor, action: action) { Text(title) }
    }
    public var body: some View { AppButton(enabled: enabled, kind: destructive ? .destructiveText : .text, containerColor: containerColor, contentColor: contentColor, action: action) { label } }
}
public struct AppIconButton: View {
    @Environment(\.loopMastButton) private var mast
    let containerColor: Color?; let contentColor: Color?
    let icon: AppIcons; let label: String; let enabled: Bool; let tonal: Bool
    let size: CGFloat; let iconSize: CGFloat; let action: () -> Void
    public init(_ icon: AppIcons, label: String, enabled: Bool = true, tonal: Bool = false,
                size: CGFloat = AppLayout.iconButtonSize, iconSize: CGFloat = AppLayout.icon, containerColor: Color? = nil, contentColor: Color? = nil, action: @escaping () -> Void) {
        self.containerColor = containerColor; self.contentColor = contentColor
        self.icon = icon; self.label = label; self.enabled = enabled; self.tonal = tonal
        self.size = size; self.iconSize = iconSize; self.action = action
    }
    public var body: some View {
        let visibleSize = mast ? AppLayout.iconTouchSize : size
        Button(action: action) { LoopControlGlyph(icon: icon, size: iconSize).frame(width: visibleSize, height: visibleSize)
                .contentShape(Rectangle().inset(by: -max(0, AppLayout.iconTouchSize - visibleSize) / 2)) }
            .buttonStyle(AppPress(container: tonal ? .surfaceContainerHighest : nil, foreground: tonal ? .onSurface : nil, morphPill: tonal,
                                  containerColor: containerColor, contentColor: contentColor))
            .accessibilityLabel(label).disabled(!enabled)
    }
}
public struct AppTonalIconButton: View {
    let containerColor: Color?; let contentColor: Color?
    let icon: AppIcons; let label: String; let enabled: Bool; let action: () -> Void
    public init(_ icon: AppIcons, label: String, enabled: Bool = true, containerColor: Color? = nil, contentColor: Color? = nil, action: @escaping () -> Void) {
        self.containerColor = containerColor; self.contentColor = contentColor
        self.icon = icon; self.label = label; self.enabled = enabled; self.action = action
    }
    public var body: some View { AppIconButton(icon, label: label, enabled: enabled, tonal: true, containerColor: containerColor, contentColor: contentColor, action: action) }
}
public struct AppButtonSpinner: View {
    public init() {}
    public var body: some View { AppCircularProgress(size: AppLayout.smallIcon, strokeWidth: AppLayout.progressRingWidth, color: nil) }
}
#Preview { KitPreview { HStack { AppButton("Continue") {}; AppTonalButton("Later") {}; AppTextButton("Clear") {} }; HStack { AppIconButton(.Add, label: "Add") {}; AppTonalIconButton(.Close, label: "Close") {}; AppButton("Disabled", enabled: false) {} } } }

private struct AppButtonFullWidthKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    public var appButtonFullWidth: Bool {
        get { self[AppButtonFullWidthKey.self] }
        set { self[AppButtonFullWidthKey.self] = newValue }
    }
}
