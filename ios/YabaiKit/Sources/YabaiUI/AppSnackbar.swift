// Plain Swift message contract. Kotlin AppSnackbar has no timer or automatic dismissal.
public struct AppSnackbarMessage: Sendable {
    public let text: String; public let actionLabel: String?; public let onAction: @MainActor @Sendable () -> Void
    public var durationMillis: Int64? { nil }
    public init(text: String, actionLabel: String? = nil, onAction: @escaping @MainActor @Sendable () -> Void = {}) {
        self.text = text; self.actionLabel = actionLabel; self.onAction = onAction
    }
}

import SwiftUI

public struct AppSnackbar<Content: View>: View {
    @Environment(\.appTheme) private var theme
    let actionLabel: String?; let onAction: () -> Void; let containerColor: Color?; let contentColor: Color?; let actionContentColor: Color
    let shape: AnyShape; let content: Content
    public init(actionLabel: String? = nil, onAction: @escaping () -> Void = {}, shape: some Shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl),
                containerColor: Color? = nil, contentColor: Color? = nil, actionContentColor: Color, @ViewBuilder content: () -> Content) {
        self.actionLabel = actionLabel; self.onAction = onAction; self.shape = AnyShape(shape); self.containerColor = containerColor
        self.contentColor = contentColor; self.actionContentColor = actionContentColor; self.content = content()
    }
    public init(message: AppSnackbarMessage, actionContentColor: Color) where Content == Text {
        self.init(actionLabel: message.actionLabel, onAction: message.onAction, actionContentColor: actionContentColor) { Text(message.text) }
    }
    /// The system has no inverse-primary token yet. Action variants require the caller's colour;
    /// the text-only convenience has no action to colour.
    public init(containerColor: Color? = nil, contentColor: Color? = nil, @ViewBuilder content: () -> Content) {
        self.init(containerColor: containerColor, contentColor: contentColor, actionContentColor: .clear, content: content)
    }
    public var body: some View {
        HStack(spacing: AppLayout.controlInset) {
            content.appTextStyle(DesignTokens.Typography.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
            if let actionLabel { AppTextButton(actionLabel, contentColor: actionContentColor, action: onAction) }
        }.foregroundStyle(contentColor ?? theme.colors[.inverseOnSurface].color).padding(.horizontal, AppLayout.menuInset).padding(.vertical, AppLayout.smallGap)
            .frame(minHeight: 48).background(containerColor ?? theme.colors[.inverseSurface].color, in: shape)
            .accessibilityElement(children: .contain)
    }
}
