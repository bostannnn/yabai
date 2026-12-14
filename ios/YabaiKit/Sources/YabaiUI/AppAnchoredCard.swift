import SwiftUI

public enum AppAnchoredCardDefaults {
    public static let maxWidth: CGFloat = 380
    public static let gap: CGFloat = 12
    public static let elevation: CGFloat = 8
}
/// Kotlin roundToInt rounds halves toward positive infinity; dimensions here are integer pixels/points.
public func placeAnchoredCard(anchor: CGRect?, card: CGSize, window: CGSize, gutter: Int, gap: Int) -> CGPoint {
    let cw = Int(card.width), ch = Int(card.height), ww = Int(window.width), wh = Int(window.height)
    let maxX = max(gutter, ww - gutter - cw), maxY = max(gutter, wh - gutter - ch)
    guard let anchor else { return CGPoint(x: (ww - cw) / 2, y: (wh - ch) / 2) }
    let x = min(maxX, max(gutter, Int(floor(anchor.midX - CGFloat(cw) / 2 + 0.5))))
    let below = Int(floor(anchor.maxY + 0.5)) + gap, above = Int(floor(anchor.minY + 0.5)) - gap - ch
    let y: Int
    if below + ch <= wh - gutter { y = below }
    else if above >= gutter { y = above }
    else if CGFloat(wh) - anchor.maxY > anchor.minY { y = below }
    else { y = above }
    return CGPoint(x: x, y: min(maxY, max(gutter, y)))
}
private struct AnchoredCardLayout: Layout {
    let anchor: CGRect?; let maxWidth: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let view = subviews.first else { return }
        let room = ProposedViewSize(width: max(0, min(maxWidth, bounds.width - AppLayout.gutter * 2)), height: max(0, bounds.height - AppLayout.gutter * 2))
        let measured = view.sizeThatFits(room)
        let size = CGSize(width: min(measured.width, room.width ?? measured.width), height: min(measured.height, room.height ?? measured.height))
        let point = placeAnchoredCard(anchor: anchor, card: size, window: bounds.size, gutter: Int(AppLayout.gutter), gap: Int(AppAnchoredCardDefaults.gap))
        view.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .init(size))
    }
}
public struct AppAnchoredCard<Content: View>: View {
    @State private var entered = false
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let anchor: CGRect?; let onDismissRequest: () -> Void; let maxWidth: CGFloat; let dismissOnOutsideTap: Bool; let content: Content
    public init(anchor: CGRect?, onDismissRequest: @escaping () -> Void, maxWidth: CGFloat = AppAnchoredCardDefaults.maxWidth,
                dismissOnOutsideTap: Bool = true, @ViewBuilder content: () -> Content) {
        self.anchor = anchor; self.onDismissRequest = onDismissRequest; self.maxWidth = maxWidth
        self.dismissOnOutsideTap = dismissOnOutsideTap; self.content = content()
    }
    public var body: some View {
        ZStack {
            if dismissOnOutsideTap { Color.clear.contentShape(Rectangle()).onTapGesture(perform: onDismissRequest).accessibilityHidden(true) }
            AnchoredCardLayout(anchor: anchor, maxWidth: maxWidth) {
                ClampedCardLayout {
                    AppPanel(color: .surfaceContainerHigh) { content.padding(AppLayout.inset) }.environment(\.layoutDirection, direction)
                }.clipped()
                    .shadow(color: AppBookType.coverShadow.opacity(0.25), radius: AppAnchoredCardDefaults.elevation)
                    .contentShape(Rectangle()).onTapGesture {}
                    .scaleEffect(reduceMotion || entered ? 1 : 0.96)
                    .animation(reduceMotion ? nil : AppMotion.spatial, value: entered)
                    .opacity(reduceMotion || entered ? 1 : 0)
                    .animation(reduceMotion ? nil : AppMotion.effects, value: entered)
                    .onAppear { entered = true }
            }.environment(\.layoutDirection, .leftToRight)
        }.accessibilityElement(children: .contain)
            .accessibilityAddTraits(dismissOnOutsideTap ? .isModal : [])
            .accessibilityAction(.escape, onDismissRequest)
            .onKeyPress(.escape) { onDismissRequest(); return .handled }
            #if os(macOS)
            .onExitCommand(perform: onDismissRequest)
            #endif
    }
}

private struct ClampedCardLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let size = view.sizeThatFits(proposal)
        return CGSize(width: min(size.width, proposal.width ?? size.width), height: min(size.height, proposal.height ?? size.height))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size))
    }
}
