import SwiftUI

/// Where the cards of a pile lie. The rule of the folders on Lists (`AppFolderDrawerMetrics`) for cards of any height:
/// a card stops at the top, the next one slides over it, and four edges stay to be seen.
public nonisolated struct AppCardPileMetrics: Sendable, Equatable {
    public static let edges = AppFolderDrawerMetrics.edges
    /// The natural top of every card, from the top of the first one.
    public let tops: [CGFloat]
    public let edge: CGFloat
    /// How far a card goes up past its edge before it stops: a card higher than the screen first shows its end.
    private let passes: [CGFloat]
    /// How much an earlier card would hang out below this one.
    public let hangs: [CGFloat]
    private let height, viewport: CGFloat

    public init(heights: [CGFloat], spacing: CGFloat, viewport: CGFloat, edge: CGFloat) {
        self.edge = edge
        var y: CGFloat = 0, highest: CGFloat = 0
        var tops: [CGFloat] = [], passes: [CGFloat] = [], hangs: [CGFloat] = []
        for (index, height) in heights.enumerated() {
            tops.append(y)
            passes.append(max(0, edge * CGFloat(min(index, Self.edges)) + height - max(viewport, edge)))
            hangs.append(max(0, highest - height))
            highest = max(highest, height)
            y += height + spacing
        }
        self.tops = tops
        self.passes = passes
        self.hangs = hangs
        height = max(0, y - spacing)
        self.viewport = viewport
    }

    /// The room to keep under the last card, so that the page ends when it lies on top of its pile.
    /// `below` is what the page still has under the pile.
    public func room(below: CGFloat = 0) -> CGFloat {
        guard tops.count > 1 else { return 0 }
        return max(0, scrolledTo(index: tops.count - 1) + viewport - height - below)
    }

    /// The scroll at which a card stops.
    public func scrolledTo(index: Int) -> CGFloat {
        tops[index] - edge * CGFloat(min(index, Self.edges)) + passes[index]
    }

    /// The card in front, with the part of the way that the next one has come.
    public func reached(scrolled: CGFloat) -> CGFloat {
        guard tops.count > 1, scrolled > scrolledTo(index: 0) else { return 0 }
        var front = 0
        while front + 1 < tops.count, scrolled >= scrolledTo(index: front + 1) { front += 1 }
        guard front + 1 < tops.count else { return CGFloat(front) }
        let from = scrolledTo(index: front), to = scrolledTo(index: front + 1)
        return CGFloat(front) + (to > from ? (scrolled - from) / (to - from) : 0)
    }

    public func depth(index: Int, scrolled: CGFloat) -> CGFloat {
        max(0, reached(scrolled: scrolled) - CGFloat(index))
    }

    public func top(index: Int, scrolled: CGFloat) -> CGFloat {
        let front = reached(scrolled: scrolled)
        guard CGFloat(index) < front else { return tops[index] - scrolled }
        let last = tops.count - 1
        let leaving = front >= CGFloat(last) ? max(0, scrolled - scrolledTo(index: last)) : 0
        return edge * (CGFloat(index) - max(0, front - CGFloat(Self.edges))) - passes[index] - leaving
    }
}

/// Cards of a page that lie on each other when they reach the top, like the folders on Lists. The cards keep their
/// places in the layout. The page ends when the last card lies on top of the pile.
public struct AppCardPile<ID: Hashable & Sendable, Card: View>: View {
    private typealias Folder = AppListFolderDefaults
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @State private var heights: [ID: CGFloat] = [:]
    private let ids: [ID]
    private let spacing, radius, viewport, below: CGFloat
    private let space: UUID?
    private let card: (ID) -> Card

    /// `space` names the coordinate space of the scroll view, `viewport` is its height. Without them the cards scroll.
    /// `below` is what the page still has under the pile, such as its bottom padding.
    public init(_ ids: [ID], spacing: CGFloat = AppLayout.gridGap, radius: CGFloat = DesignTokens.Radius.radiusContainer,
                space: UUID?, viewport: CGFloat, below: CGFloat = .zero, @ViewBuilder card: @escaping (ID) -> Card) {
        self.ids = ids
        self.spacing = spacing
        self.radius = radius
        self.space = space
        self.viewport = viewport
        self.below = below
        self.card = card
    }

    private var metrics: AppCardPileMetrics? {
        // Whoever goes from control to control would land on covered ones.
        guard space != nil, viewport > 0, ids.count > 1, !type.isAccessibilitySize, !voiceOver, !switchControl
        else { return nil }
        let known = ids.compactMap { heights[$0] }
        guard known.count == ids.count else { return nil }
        return .init(heights: known, spacing: spacing, viewport: viewport, edge: Folder.edge)
    }

    public var body: some View {
        let metrics = metrics
        let sinks = !reduceMotion && !colors.highContrast
        VStack(spacing: spacing) {
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                card(id)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[id] = $0 }
                    .modifier(PiledCard(index: index, metrics: metrics, space: space, radius: radius, sinks: sinks))
                    .zIndex(Double(index))
            }
        }.padding(.bottom, metrics?.room(below: below) ?? .zero)
    }
}

private struct PiledCard: ViewModifier {
    private typealias Folder = AppListFolderDefaults
    @Environment(\.loopColors) private var colors
    let index: Int
    let metrics: AppCardPileMetrics?
    let space: UUID?
    let radius: CGFloat
    let sinks: Bool

    func body(content: Content) -> some View {
        let index = index, metrics = metrics, space = space, sinks = sinks
        let shape = RoundedRectangle(cornerRadius: radius)
        content
            .overlay {
                if sinks, metrics != nil {
                    shape.fill(AppBookType.coverShadow).visualEffect { effect, proxy in
                        effect.opacity(Self.place(index, metrics, space, proxy).map {
                            Double(AppFolderDrawerMetrics.dim(depth: $0.depth))
                        } ?? 0)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if let metrics {
                    ZStack {
                        // The page itself, below a card that is shorter than one it lies on. It takes the taps there:
                        // what it hides must not answer.
                        let hang = metrics.hangs[index]
                        if hang > 0 {
                            colors.background.padding(.top, radius).padding(.bottom, -hang)
                            // Wider below the card, where the longer one's shadow would show on both sides.
                            Color.clear.overlay(alignment: .bottom) {
                                colors.background.frame(height: hang).padding(.horizontal, -2 * Folder.castRadius).offset(y: hang)
                            }
                        }
                        if !colors.highContrast {
                            shape.inset(by: Folder.castInset).fill(colors.raised)
                                .shadow(color: Folder.cast, radius: Folder.castRadius, y: Folder.castOffset)
                                .allowsHitTesting(false)
                        }
                    }.accessibilityHidden(true)
                }
            }
            .visualEffect { effect, proxy in
                let place = Self.place(index, metrics, space, proxy)
                let depth = place?.depth ?? 0
                return effect.scaleEffect(sinks ? AppFolderDrawerMetrics.scale(depth: depth) : 1, anchor: .top)
                    .offset(y: place?.shift ?? 0).opacity(depth > AppFolderDrawerMetrics.hidden ? 0 : 1)
            }
    }

    private nonisolated static func place(_ index: Int, _ metrics: AppCardPileMetrics?, _ space: UUID?,
                                          _ proxy: GeometryProxy) -> (depth: CGFloat, shift: CGFloat)? {
        guard let metrics, let space, metrics.tops.indices.contains(index) else { return nil }
        let y = proxy.frame(in: .named(space)).minY
        let scrolled = metrics.tops[index] - y
        return (metrics.depth(index: index, scrolled: scrolled), metrics.top(index: index, scrolled: scrolled) - y)
    }
}

extension View {
    /// For a row that stays while cards pile up under it. The scroll view below it turns its clip off; this row hides
    /// what goes up behind it and fades out over the gap under itself, where the shadow of the card at the top lies.
    public func appStaysAboveScroll(gap: CGFloat = AppLayout.gridGap) -> some View { modifier(StaysAboveScroll(gap: gap)) }
}

private struct StaysAboveScroll: ViewModifier {
    @Environment(\.loopColors) private var colors
    let gap: CGFloat
    func body(content: Content) -> some View {
        content.padding(.bottom, gap)
            .background {
                VStack(spacing: .zero) {
                    colors.background
                    LinearGradient(colors: [colors.background, colors.background.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: gap)
                }.ignoresSafeArea(edges: [.top, .horizontal]).accessibilityHidden(true)
            }
            .zIndex(1)
    }
}
