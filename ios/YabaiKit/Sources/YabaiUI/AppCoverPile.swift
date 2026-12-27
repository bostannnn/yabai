import SwiftUI

extension EnvironmentValues {
    /// A transition can draw these jackets itself, including the outline and shadow.
    @Entry package var travellingPileIndices: Set<Int> = []
}

extension AppCoverPileState {
    /// The same centre displacement, scale and shade the drawing uses, in cover widths.
    package func landing(_ index: Int) -> (offset: CGFloat, scale: CGFloat, shade: CGFloat)? {
        let d = distance(index)
        guard pileAlpha(d, count) > 0 else { return nil }
        return (CGFloat(pileOffset(d, spread)), CGFloat(pileScale(d)), CGFloat(pileShade(d)))
    }
}

/// The drawing alone. A scrolling page can put the gesture and the adjustable element on a separate window.
public struct AppCoverPile<Outline: Shape, Cover: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.loopColors) private var colors
    private let state: AppCoverPileState
    private let count: Int
    private let coverSize: CGSize
    private let gathered: () -> Float
    private let shape: (Int) -> Outline
    private let cover: (Int) -> Cover

    public init(state: AppCoverPileState, count: Int, coverSize: CGSize,
                gathered: @escaping () -> Float = { 0 },
                shape: @escaping (Int) -> Outline = { _ in AppCoverShape() },
                @ViewBuilder cover: @escaping (Int) -> Cover) {
        self.state = state
        self.count = max(count, 0)
        self.coverSize = coverSize
        self.gathered = gathered
        self.shape = shape
        self.cover = cover
    }

    public var body: some View {
        // Use the caller's new bounds even during the pass before onChange runs.
        let front = count == state.count ? state.front : min(state.settled, max(0, count - 1))
        let ready = (0..<count).filter { abs(pileDistance($0, Float(front), count)) <= 3 }
        ZStack {
            ForEach(ready, id: \.self) { index in
                let outline = shape(index)
                let rank = abs(pileDistance(index, Float(front), count))
                cover(index)
                    .frame(width: coverSize.width, height: coverSize.height)
                    .clipShape(outline)
                    .overlay {
                        if !colors.highContrast { outline.stroke(.white.opacity(0.18), lineWidth: 1) }
                    }
                    .modifier(PileLayer(state: state, index: index, size: coverSize, gathered: gathered,
                                        outline: outline, colors: colors))
                    .zIndex(-Double(pileRound(rank)))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: coverSize.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: count, initial: true) { _, value in state.counts(value) }
        .onChange(of: reduceMotion, initial: true) { _, value in state.reduceMotion = value }
    }
}

private struct PileLayer<Outline: Shape>: ViewModifier {
    @Environment(\.travellingPileIndices) private var travelling
    let state: AppCoverPileState
    let index: Int
    let size: CGSize
    let gathered: () -> Float
    let outline: Outline
    let colors: LoopColors

    func body(content: Content) -> some View {
        let distance = state.distance(index)
        let behind = min(1, abs(distance) * 2)
        let progress = gathered()
        let offset = pileOffset(distance, state.spread) * (1 - behind * pileRamp(progress, 0, 1))
        let alpha = pileAlpha(distance, state.count) * (1 - behind * pileRamp(progress, 0.24, 0.84))
        content
            .background {
                if !colors.highContrast {
                    PileCasts(size: size, outline: outline).opacity(Double(pileCast(distance)))
                }
            }
            .overlay {
                if colors.highContrast {
                    outline.stroke(colors.onBackground, lineWidth: 1)
                } else {
                    outline.fill(LoopColors.rgb(0x0A0810).opacity(Double(pileShade(distance))))
                }
            }
            .scaleEffect(CGFloat(pileScale(distance)))
            // SwiftUI mirrors a positive horizontal offset toward the trailing edge in RTL.
            .offset(x: CGFloat(offset) * size.width)
            .opacity(travelling.contains(index) ? 0 : Double(alpha * state.opacity))
    }
}

// Render both casts into a single, padded bitmap. Identical outlines share it across books and turns.
private struct PileCasts<Outline: Shape>: View {
    let size: CGSize
    let outline: Outline

    var body: some View {
        let rect = CGRect(origin: .zero, size: size)
        let inset = min(8, min(size.width, size.height) / 2)
        let full = outline.path(in: rect)
        let small = outline.path(in: rect.insetBy(dx: inset, dy: inset))
        if let cast = PileCastCache.image(size: size, full: full, small: small) {
            Image(decorative: cast, scale: 1).fixedSize()
        }
    }
}

@MainActor private enum PileCastCache {
    private struct Entry {
        let size: CGSize
        let full, small: Path
        let image: CGImage
    }
    private static var entries: [Entry] = []

    static func image(size: CGSize, full: Path, small: Path) -> CGImage? {
        if let hit = entries.first(where: { $0.size == size && $0.full == full && $0.small == small }) {
            return hit.image
        }
        // Three sigma beyond the lower cast, including its 22-point fall.
        let casts = ZStack {
            small.fill(.black.opacity(0.5)).blur(radius: 14).offset(y: 22)
            full.fill(.black.opacity(0.3)).blur(radius: 2.9).offset(y: 2)
        }.frame(width: size.width, height: size.height).padding(64)
        guard let image = ImageRenderer(content: casts).cgImage else { return nil }
        if entries.count >= 8 { entries.removeFirst() }
        entries.append(Entry(size: size, full: full, small: small, image: image))
        return image
    }
}
