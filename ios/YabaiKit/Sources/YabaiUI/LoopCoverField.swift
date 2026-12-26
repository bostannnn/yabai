import SwiftUI

public struct LoopCoverField: View {
    @Environment(\.loopColors) private var colors
    private let state: AppCoverPileState?
    private let tones: [LoopCoverTones]

    public init(state: AppCoverPileState, tones: [LoopCoverTones]) {
        self.state = state
        self.tones = tones
    }

    public init(tones: LoopCoverTones) {
        state = nil
        self.tones = [tones]
    }

    public var body: some View {
        if colors.highContrast {
            colors.raised
        } else {
            // Only a new palette animates. Changing the position samples the in-flight palettes immediately.
            CoverGround(state: state, animatableData: ToneVector(tones))
                .animation(AppMotion.effects, value: tones)
                // Another number of books is another ground: a book that is new to it would ease in from black.
                .id(tones.count)
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}

extension AppCoverPileState {
    func fieldTones(_ at: (Int) -> LoopCoverTones) -> LoopCoverTones {
        if let fade { return at(fade.from).mixedWith(at(fade.to), share: fade.share) }
        let next = around(front + (lean < 0 ? -1 : 1))
        return at(front).mixedWith(at(next), share: pileRamp(abs(lean), 0, 1))
    }
}

private struct CoverGround: View, Animatable {
    let state: AppCoverPileState?
    nonisolated var animatableData: ToneVector

    var body: some View {
        let tones = state?.fieldTones(animatableData.at) ?? animatableData.at(0)
        let empty = animatableData.values.isEmpty
        Canvas(colorMode: .nonLinear) { context, size in
            guard !empty else { return }
            let bounds = Path(CGRect(origin: .zero, size: size))
            context.clip(to: bounds)
            context.fill(bounds, with: .linearGradient(Gradient(colors: [tones.deep.color, tones.night.color]),
                                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            func pool(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
                var layer = context
                layer.translateBy(x: size.width * x, y: size.height * y)
                layer.scaleBy(x: size.width * width, y: size.height * height)
                let circle = Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2))
                layer.fill(circle, with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                                                         center: .zero, startRadius: 0, endRadius: 1))
            }
            pool(tones.deep.coverMix(tones.glow, 0.4).color, 0.04, 0.40, 0.80, 0.44)
            pool(tones.glow.color, 0.82, 0.04, 0.90, 0.52)
        }
    }
}

// Nine opaque sRGB channels per book. Keep all entries animatable, including those outside the visible pile.
private struct ToneVector: VectorArithmetic {
    var values: [Double]
    static let zero = Self([])

    init(_ tones: [LoopCoverTones]) {
        values = tones.flatMap { [$0.deep, $0.glow, $0.night].flatMap { [$0.red, $0.green, $0.blue] } }
    }

    func at(_ index: Int) -> LoopCoverTones {
        guard values.count >= 9 else { return loopCoverTones(nil) }
        let base = min(max(0, index), values.count / 9 - 1) * 9
        func color(_ i: Int) -> AppRGBA {
            AppRGBA(red: values[i], green: values[i + 1], blue: values[i + 2], alpha: 1)
        }
        return LoopCoverTones(deep: color(base), glow: color(base + 3), night: color(base + 6))
    }

    static func + (lhs: Self, rhs: Self) -> Self { lhs.combined(rhs, +) }
    static func - (lhs: Self, rhs: Self) -> Self { lhs.combined(rhs, -) }

    private func combined(_ rhs: Self, _ operation: (Double, Double) -> Double) -> Self {
        var result = Self.zero
        result.values = (0..<max(values.count, rhs.values.count)).map { i in
            operation(i < values.count ? values[i] : 0, i < rhs.values.count ? rhs.values[i] : 0)
        }
        return result
    }

    mutating func scale(by rhs: Double) {
        for i in values.indices { values[i] *= rhs }
    }
    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
}
