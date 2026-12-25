import SwiftUI

public enum AppEmptyStateDefaults {
    public static let drawingWidth: CGFloat = 170
    public static let drawingHeight: CGFloat = 118
    public static let strokeWidth: CGFloat = 2.4
    public static let bodyMaxWidth: CGFloat = 360
}
public struct AppEmptyState<Drawing: View, Actions: View>: View {
    @Environment(\.appTheme) private var theme
    let title: String; let message: String; let drawing: Drawing; let actions: Actions
    public init(_ title: String, body: String, @ViewBuilder drawing: () -> Drawing = { AppEmptyStateBooks() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title; message = body; self.drawing = drawing(); self.actions = actions()
    }
    public var body: some View {
        VStack(spacing: 0) {
            drawing
            Text(title).appTextStyle(DesignTokens.Typography.panelTitle.adjusted(size: 28, lineHeight: 34, weight: AppWeight.strong))
                .multilineTextAlignment(.center).padding(.top, AppLayout.dialogInset).accessibilityAddTraits(.isHeader)
            Text(message).appTextStyle(DesignTokens.Typography.bodyMedium.adjusted(size: 14, lineHeight: 20))
                .foregroundStyle(theme.colors[.onSurfaceVariant].color).multilineTextAlignment(.center)
                .frame(maxWidth: AppEmptyStateDefaults.bodyMaxWidth).padding(.top, AppLayout.headingGap)
            if Actions.self != EmptyView.self {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppLayout.controlInset) { actions }.fixedSize(horizontal: true, vertical: false)
                    VStack(spacing: AppLayout.controlInset) { actions }
                        .environment(\.appButtonFullWidth, true)
                        .frame(maxWidth: AppEmptyStateDefaults.bodyMaxWidth)
                }.padding(.top, AppLayout.inset)
            }
        }.frame(maxWidth: .infinity).padding(.horizontal, AppLayout.dialogInset).padding(.vertical, 40)
    }
}
public struct AppEmptyStateBooks: View {
    @Environment(\.appTheme) private var theme
    let background: Color?
    public init(background: Color? = nil) { self.background = background }
    public var body: some View {
        Canvas { context, size in
            let shelfY = size.height - 14
            let ink = theme.colors[.onSurfaceVariant].color, fill = background ?? theme.colors[.background].color
            let stroke = StrokeStyle(lineWidth: AppEmptyStateDefaults.strokeWidth, lineCap: .round)
            for (x, y, angle) in [(size.width / 2 - 50, shelfY - 60, -7.0), (size.width / 2 + 12, shelfY - 60, 6.0), (size.width / 2 - 19, shelfY - 68, 0.0)] {
                var book = context
                book.translateBy(x: x + 19, y: y + 54); book.rotate(by: .degrees(angle)); book.translateBy(x: -19, y: -54)
                let path = Path(roundedRect: CGRect(x: 0, y: 0, width: 38, height: 54), cornerRadius: 5)
                book.fill(path, with: .color(fill)); book.stroke(path, with: .color(ink), style: stroke)
            }
            var line = Path(); line.move(to: CGPoint(x: size.width / 2 - 64, y: shelfY)); line.addLine(to: CGPoint(x: size.width / 2 + 64, y: shelfY))
            context.stroke(line, with: .color(ink), style: stroke)
        }.frame(width: AppEmptyStateDefaults.drawingWidth, height: AppEmptyStateDefaults.drawingHeight).accessibilityHidden(true)
    }
}
