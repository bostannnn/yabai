import SwiftUI

public struct AppPanelHeader<Actions: View>: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopSheet) private var loop
    let containerColor: Color?; let contentColor: Color?
    let title: String?; let subtitle: String?; let onBack: (() -> Void)?; let onClose: (() -> Void)?
    let closeIdentifier: String?
    let backLabel: String; let closeLabel: String; let actions: Actions
    public init(_ title: String?, subtitle: String? = nil, onBack: (() -> Void)? = nil, onClose: (() -> Void)? = nil,
                backContentDescription: String = "Back", closeContentDescription: String = "Close", closeIdentifier: String? = nil,
                containerColor: Color? = nil, contentColor: Color? = nil,
                @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.containerColor = containerColor; self.contentColor = contentColor
        self.title = title; self.subtitle = subtitle; self.onBack = onBack; self.onClose = onClose
        self.closeIdentifier = closeIdentifier
        backLabel = backContentDescription; closeLabel = closeContentDescription; self.actions = actions()
    }
    public var body: some View {
        HStack(spacing: AppLayout.smallGap) {
            if let onBack { AppIconButton(.ArrowBack, label: backLabel, contentColor: contentColor, action: onBack) }
            VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                if let title {
                    if loop {
                        Text(title)
                            .loopText(LoopType.section.adjusted(size: 21, lineHeight: 27),
                                      naturalHeight: true, relativeTo: .title)
                            .accessibilityAddTraits(.isHeader)
                    } else {
                        Text(title).appTextStyle(DesignTokens.Typography.panelTitle)
                            .lineLimit(1).accessibilityAddTraits(.isHeader)
                    }
                }
                if let subtitle { Text(subtitle).appTextStyle(DesignTokens.Typography.labelMedium).foregroundStyle(contentColor?.opacity(0.74) ?? theme.colors[.onSurfaceVariant].color).lineLimit(2) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            actions
            if let onClose {
                let button = AppIconButton(.Close, label: closeLabel, tonal: loop,
                                           iconSize: loop ? 18 : AppLayout.icon,
                                           contentColor: contentColor, action: onClose)
                if let closeIdentifier { button.accessibilityIdentifier(closeIdentifier) } else { button }
            }
        }.modifier(AppForegroundColor(color: contentColor))
            .padding(.leading, onBack == nil ? AppLayout.inset : AppLayout.headingGap)
            .padding(.trailing, AppLayout.headingGap)
            .padding(.top, AppLayout.gridGap).padding(.bottom, AppLayout.headingGap)
            .frame(minHeight: AppLayout.rowHeight)
            .background { if let containerColor { containerColor } }
    }
}
#Preview { KitPreview { AppPanelHeader("Filters", subtitle: "Showing all 35", onClose: {}); AppPanelHeader("Author", onBack: {}, onClose: {}); AppPanelHeader(nil, onClose: {}) } }
