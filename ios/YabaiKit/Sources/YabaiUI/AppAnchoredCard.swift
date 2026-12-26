import SwiftUI

public enum AppAnchoredCardDefaults {
    public static let maxWidth: CGFloat = 380
    public static let gap: CGFloat = 12
    /// Less room than this both under and over the anchor, and the card goes beside it.
    public static let minHeight: CGFloat = 240
    /// The narrowest the card gets beside its anchor.
    public static let minWidth: CGFloat = 220
}

public struct AppAnchoredCardClearance: Equatable, Sendable {
    public let above, below, beside: CGFloat

    public init(above: CGFloat = 0, below: CGFloat = 0, beside: CGFloat = 0) {
        self.above = above
        self.below = below
        self.beside = beside
    }
}

/// The side of the anchor the card goes to, and how wide it can be there.
struct AnchoredCardSide: Equatable {
    let after: Bool
    let room: CGFloat

    func place(anchor: CGRect, card: CGSize, window: CGSize, gutter: CGFloat, gap: CGFloat) -> CGPoint {
        CGPoint(x: after ? anchor.maxX.rounded() + gap : anchor.minX.rounded() - gap - card.width,
                y: min(max(gutter, window.height - gutter - card.height), max(gutter, (anchor.midY - card.height / 2).rounded())))
    }
}

/// The room beside the anchor where the window is too short to put a card under or over it: a phone on its
/// side. Nil when there is room under or over it, or too little on either side: then `placeAnchoredCard` decides.
func anchoredCardSide(anchor: CGRect, window: CGSize, gutter: CGFloat, gap: CGFloat,
                      minWidth: CGFloat = AppAnchoredCardDefaults.minWidth,
                      minHeight: CGFloat = AppAnchoredCardDefaults.minHeight) -> AnchoredCardSide? {
    guard max(anchor.minY, window.height - anchor.maxY).rounded() - gap - gutter < minHeight else { return nil }
    let before = anchor.minX.rounded() - gap - gutter
    let after = window.width - anchor.maxX.rounded() - gap - gutter
    let side = AnchoredCardSide(after: after >= before, room: max(before, after))
    return side.room >= minWidth ? side : nil
}
/// Kotlin roundToInt rounds halves toward positive infinity; dimensions here are integer pixels/points.
public func placeAnchoredCard(anchor: CGRect?, card: CGSize, window: CGSize, gutter: Int, gap: Int,
                              clearance: AppAnchoredCardClearance = .init()) -> CGPoint {
    let cw = Int(card.width), ch = Int(card.height), ww = Int(window.width), wh = Int(window.height)
    let maxX = max(gutter, ww - gutter - cw), maxY = max(gutter, wh - gutter - ch)
    guard let anchor else { return CGPoint(x: (ww - cw) / 2, y: (wh - ch) / 2) }
    let x = min(maxX, max(gutter, Int(floor(anchor.midX - CGFloat(cw) / 2 + 0.5))))
    let top = anchor.minY - clearance.above, bottom = anchor.maxY + clearance.below
    let below = Int(floor(bottom + 0.5)) + gap, above = Int(floor(top + 0.5)) - gap - ch
    let y: Int
    if below + ch <= wh - gutter { y = below }
    else if above >= gutter { y = above }
    else if CGFloat(wh) - bottom > top { y = below }
    else { y = above }
    return CGPoint(x: x, y: min(maxY, max(gutter, y)))
}
private struct AnchoredCardLayout: Layout {
    let anchor: CGRect?; let maxWidth: CGFloat; let clearance: AppAnchoredCardClearance
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let view = subviews.first else { return }
        let gutter = AppLayout.gutter, gap = AppAnchoredCardDefaults.gap
        let cleared = anchor.map {
            CGRect(x: $0.minX - clearance.beside, y: $0.minY - clearance.above, width: $0.width + clearance.beside * 2,
                   height: $0.height + clearance.above + clearance.below)
        }
        let beside = cleared.flatMap { anchoredCardSide(anchor: $0, window: bounds.size, gutter: gutter, gap: gap) }
        // Propose only the free rectangle. The card reserves its controls before sizing the scrolling body.
        var height = bounds.height - gutter * 2
        if let cleared, beside == nil {
            height = min(height, floor(max(cleared.minY, bounds.height - cleared.maxY) - gap - gutter))
        }
        let room = ProposedViewSize(width: max(0, min(maxWidth, beside?.room ?? bounds.width - gutter * 2)),
                                    height: max(0, height))
        let measured = view.sizeThatFits(room)
        let size = CGSize(width: min(measured.width, room.width ?? measured.width), height: min(measured.height, room.height ?? measured.height))
        let point = if let beside, let cleared { beside.place(anchor: cleared, card: size, window: bounds.size, gutter: gutter, gap: gap) }
            else { placeAnchoredCard(anchor: anchor, card: size, window: bounds.size, gutter: Int(gutter), gap: Int(gap), clearance: clearance) }
        view.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .init(size))
    }
}
public struct AppAnchoredCard<Content: View>: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    let clearance: AppAnchoredCardClearance
    @State private var entered = false
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let anchor: CGRect?; let onDismissRequest: () -> Void; let maxWidth: CGFloat; let dismissOnOutsideTap: Bool; let content: Content
    public init(anchor: CGRect?, onDismissRequest: @escaping () -> Void, maxWidth: CGFloat = AppAnchoredCardDefaults.maxWidth,
                dismissOnOutsideTap: Bool = true, clearance: AppAnchoredCardClearance = .init(),
                @ViewBuilder content: () -> Content) {
        self.clearance = clearance
        self.anchor = anchor; self.onDismissRequest = onDismissRequest; self.maxWidth = maxWidth
        self.dismissOnOutsideTap = dismissOnOutsideTap; self.content = content()
    }
    public var body: some View {
        let depth = LoopSurfaceDepth(colors: colors, oled: theme.id == .oled,
                                     increasedContrast: contrast == .increased, readerPhone: false)
        let shape = RoundedRectangle(cornerRadius: UnifiedReaderPresentationTokens().cardCornerRadius, style: .circular)
        ZStack {
            if dismissOnOutsideTap { Color.clear.contentShape(Rectangle()).onTapGesture(perform: onDismissRequest).accessibilityHidden(true) }
            AnchoredCardLayout(anchor: anchor, maxWidth: maxWidth, clearance: clearance) {
                ClampedCardLayout {
                    content.padding(AppLayout.inset).appContentColor(colors.onBackground)
                        .environment(\.layoutDirection, direction)
                }
                    .clipShape(shape)
                    .background {
                        LoopPanelFill().clipShape(shape)
                            .shadow(color: depth.shadow, radius: depth.radius, y: depth.offset)
                            .allowsHitTesting(false)
                    }
                    .overlay { shape.strokeBorder(depth.edge, lineWidth: AppLayout.hairline).allowsHitTesting(false) }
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
