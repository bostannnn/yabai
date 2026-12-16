import SwiftUI

/// Aurora keeps the data still. Only the pools of light and the threads behind the plot move.
public struct AppJournalLight: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scene
    @Environment(\.loopAmbientActive) private var active
    @State private var visible = false
    private let calendar: Bool

    public init(calendar: Bool) { self.calendar = calendar }

    public var body: some View {
        if !colors.highContrast {
            Group {
                if visible && scene == .active && active && !reduced {
                    TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
                        field(time: tick.date.timeIntervalSinceReferenceDate)
                    }
                } else {
                    field(time: 0)
                }
            }
            .onScrollVisibilityChange(threshold: 0.05) { visible = $0 }
            .onDisappear { visible = false }
            .accessibilityHidden(true).allowsHitTesting(false)
        }
    }

    private func field(time: TimeInterval) -> some View {
        let graphite = colors.background == LoopColors.palettes[.graphite]?.background
        let tint = calendar ? colors.positive : colors.journalGlow
        let base = graphite ? LoopColors.rgb(calendar ? 0x153D4B : 0x131555) : colors.raised
        let shine = graphite ? LoopColors.rgb(calendar ? 0x089A9D : 0x692CFF) : tint
        let strength = graphite ? 1.0 : 0.48
        return Canvas { context, size in
            let w = size.width, h = size.height
            let rect = Path(CGRect(origin: .zero, size: size))
            context.fill(rect, with: .linearGradient(Gradient(colors: [colors.background, base]),
                startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            func pool(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ intensity: Double) {
                context.fill(rect, with: .radialGradient(
                    Gradient(colors: [color.opacity(intensity * strength), color.opacity(0)]),
                    center: CGPoint(x: x * w, y: y * h), startRadius: 0, endRadius: max(1, radius * w)))
            }
            let drift = sin(time * .pi / 10)
            pool(shine, 0.87, 0.14, 0.85, 0.55)
            pool(shine, 0.35 + 0.39 * drift, 0.83 - 0.14 * drift, 0.57, 0.52)
            guard !calendar else { return }
            let sway = cos(time * .pi / 6)
            let glide = sin(time * .pi / 8)
            pool(colors.journalHourBase, 0.53 - 0.28 * glide, 0.86, 0.48, 0.36)
            pool(colors.alert, 0.73 + 0.24 * sway, 0.56 + 0.15 * glide, 0.42, 0.24)
            let thread = Gradient(colors: [colors.action.opacity(0.26), tint.opacity(0.09),
                                           colors.journalHourTop.opacity(0.09), colors.action.opacity(0.20)])
            for index in 0..<24 {
                let f = CGFloat(index) / 23
                var line = Path()
                line.move(to: CGPoint(x: 0, y: h * (0.74 - 0.035 * f + 0.08 * glide)))
                line.addCurve(to: CGPoint(x: w, y: h * (0.64 + 0.06 * f - 0.09 * glide)),
                    control1: CGPoint(x: w * (0.38 + 0.1 * sway), y: h * (0.20 + 0.28 * f + 0.13 * glide)),
                    control2: CGPoint(x: w * (0.60 + 0.1 * glide), y: h * (1.03 - 0.28 * f - 0.14 * sway)))
                context.stroke(line, with: .linearGradient(thread, startPoint: .zero,
                    endPoint: CGPoint(x: w, y: 0)), lineWidth: AppLayout.hairline)
            }
        }
    }
}
