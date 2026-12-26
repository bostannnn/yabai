import SwiftUI

public struct AppPanelHeader<Actions: View>: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopSheet) private var loop
    let containerColor: Color?; let contentColor: Color?
    @Environment(\.dynamicTypeSize) private var size
    let beside: AnyView?
    let bookTitle: Bool
    let title: String?; let subtitle: String?; let onBack: (() -> Void)?; let onClose: (() -> Void)?
    let closeIdentifier: String?; let backIdentifier: String?
    let backLabel: String; let closeLabel: String; let actions: Actions
    public init(_ title: String?, subtitle: String? = nil, onBack: (() -> Void)? = nil, onClose: (() -> Void)? = nil,
                backContentDescription: String = "Back", closeContentDescription: String = "Close", closeIdentifier: String? = nil, backIdentifier: String? = nil,
                containerColor: Color? = nil, contentColor: Color? = nil, bookTitle: Bool = false, beside: AnyView? = nil,
                @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.bookTitle = bookTitle
        self.beside = beside
        self.containerColor = containerColor; self.contentColor = contentColor
        self.title = title; self.subtitle = subtitle; self.onBack = onBack; self.onClose = onClose
        self.closeIdentifier = closeIdentifier; self.backIdentifier = backIdentifier
        backLabel = backContentDescription; closeLabel = closeContentDescription; self.actions = actions()
    }
    public var body: some View {
        HStack(spacing: AppLayout.smallGap) {
            if let onBack, loop {
                let button = LoopRoundButton("left", label: backLabel, action: onBack)
                if let backIdentifier { button.accessibilityIdentifier(backIdentifier) } else { button }
            } else if let onBack { AppIconButton(.ArrowBack, label: backLabel, contentColor: contentColor, action: onBack) }
            VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                if let title {
                    let base = loop ? LoopControlType.heading : DesignTokens.Typography.panelTitle
                    let style = bookTitle ? AppBookType.title(title, style: base) : base
                    let layout = size.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.tinyGap))
                        : AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
                    layout {
                        Text(title).loopText(style, naturalHeight: loop, relativeTo: .title)
                            .accessibilityAddTraits(.isHeader)
                        beside?.accessibilityHidden(true)
                    }
                }
                if let subtitle {
                    Text(subtitle).loopText(DesignTokens.Typography.labelMedium)
                        .foregroundStyle(contentColor?.opacity(0.74) ?? theme.colors[.onSurfaceVariant].color)
                        .lineLimit(size.isAccessibilitySize ? nil : 2)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            actions
            if let onClose, loop {
                let button = LoopRoundButton("close", label: closeLabel, action: onClose)
                if let closeIdentifier { button.accessibilityIdentifier(closeIdentifier) } else { button }
            } else if let onClose {
                let button = AppIconButton(.Close, label: closeLabel, tonal: loop,
                                           iconSize: loop ? 18 : AppLayout.icon,
                                           contentColor: contentColor, action: onClose)
                if let closeIdentifier { button.accessibilityIdentifier(closeIdentifier) } else { button }
            }
        }.modifier(AppForegroundColor(color: contentColor))
            .padding(.leading, loop ? LoopControlType.inset : (onBack == nil ? AppLayout.inset : AppLayout.headingGap))
            .padding(.trailing, loop ? LoopControlType.inset : AppLayout.headingGap)
            // The Loop close target grows by 4pt. Preserve the 64pt reader header and its center.
            .padding(.top, loop ? 14 : AppLayout.gridGap)
            .padding(.bottom, loop ? 6 : AppLayout.headingGap)
            .frame(minHeight: AppLayout.rowHeight)
            .background { if let containerColor { containerColor } }
    }
}
#Preview { KitPreview { AppPanelHeader("Filters", subtitle: "Showing all 35", onClose: {}); AppPanelHeader("Author", onBack: {}, onClose: {}); AppPanelHeader(nil, onClose: {}) } }
