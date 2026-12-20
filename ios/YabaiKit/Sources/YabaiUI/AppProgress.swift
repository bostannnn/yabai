import SwiftUI

public struct AppProgressBar: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isReadingProgress: Bool
    let fraction: Double?; let height: CGFloat; let progressOpacity: Double; let progressColor: AppColorToken; let trackColor: AppColorToken
    public init(fraction: Double?, height: CGFloat = AppLayout.progressHeight, progressColor: AppColorToken = .primary, trackColor: AppColorToken = .surfaceContainerHighest, progressOpacity: Double = 1, isReadingProgress: Bool = false) {
        self.isReadingProgress = isReadingProgress
        self.fraction = fraction.flatMap { $0.isFinite ? $0 : nil }; self.height = height; self.progressOpacity = progressOpacity; self.progressColor = progressColor; self.trackColor = trackColor
    }
    private var fill: Color {
        if isReadingProgress { return loop.primary }
        return progressColor == .primary ? loop.action : theme.colors[progressColor].color
    }
    private var track: Color {
        if isReadingProgress { return loop.surfaceContainerHigh }
        return trackColor == .surfaceContainerHighest ? loop.onBackground.opacity(loop.highContrast ? 0.6 : 0.15) : theme.colors[trackColor].color
    }
    public var body: some View {
        TimelineView(.animation(paused: fraction != nil || reduceMotion)) { clock in
            GeometryReader { proxy in
                let progress = min(1, max(0, fraction ?? 0.25))
                // Pause at the centre, where the indeterminate segment is fully visible.
                let turn = reduceMotion ? 0.5 : clock.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2
                ZStack(alignment: .leading) {
                    Rectangle().fill(track)
                    Rectangle().fill(fill.opacity(progressOpacity)).frame(width: proxy.size.width * progress)
                        .offset(x: fraction == nil ? proxy.size.width * (1 + progress) * turn - proxy.size.width * progress : 0)
                }.clipShape(Capsule()).animation(reduceMotion ? nil : AppMotion.effects, value: fraction)
            }
        }.frame(height: height).accessibilityElement().accessibilityLabel("Progress")
            .accessibilityValue(fraction.map { min(1, max(0, $0)).formatted(.percent) } ?? "In progress")
    }
}
public struct AppLinearProgress: View {
    let progress: Double?
    public init(progress: Double? = nil) { self.progress = progress }
    public var body: some View { AppProgressBar(fraction: progress) }
}
public struct AppCircularProgress: View {
    let progress: Double?; let size: CGFloat; let strokeWidth: CGFloat; let color: AppColorToken?
    public init(progress: Double? = nil, size: CGFloat = AppLayout.buttonHeight,
                strokeWidth: CGFloat = AppLayout.progressHeight, color: AppColorToken? = .primary) {
        self.progress = progress; self.size = size; self.strokeWidth = strokeWidth; self.color = color
    }
    public var body: some View {
        AppProgressArc(progress: progress, size: size, strokeWidth: strokeWidth, color: color)
            .accessibilityElement().accessibilityLabel("Progress")
            .accessibilityValue(progress.map { min(1, max(0, $0)).formatted(.percent) } ?? "In progress")
    }
}
// Only standalone indicators get a separate accessibility element. A button
// with a ring owns its own progress description and the entire touch target.
private struct AppProgressArc: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let progress: Double?; let size: CGFloat; let strokeWidth: CGFloat; let color: AppColorToken?
    var body: some View {
        TimelineView(.animation(paused: progress != nil || reduceMotion)) { clock in
            let turn = reduceMotion ? 0 : clock.date.timeIntervalSince1970.truncatingRemainder(dividingBy: 1.2) / 1.2
            Circle().inset(by: strokeWidth / 2).trim(from: 0, to: min(1, max(0, progress ?? 0.25)))
                .stroke(style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                .rotationEffect(.degrees(-90 + (progress == nil ? 360 * turn : 0)))
                .animation(reduceMotion ? nil : AppMotion.effects, value: progress)
        }.modifier(AppProgressColor(color: color)).frame(width: size, height: size)
    }
}
private struct AppProgressFill: ViewModifier {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let fraction: Double; let progress: AppColorToken; let track: AppColorToken
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Rectangle().fill(theme.colors[track].color)
                    .overlay(alignment: .leading) { Rectangle().fill((progress == .primary ? loop.action : theme.colors[progress].color)).frame(width: proxy.size.width * min(1, max(0, fraction))) }
            }
        }
    }
}
private struct AppProgressRing: ViewModifier {
    @Environment(\.appTheme) private var theme
    let progress: Double?; let diameter: CGFloat
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                let outerDiameter = max(0, min(diameter, proxy.size.width, proxy.size.height))
                Circle().strokeBorder(theme.colors[.surfaceContainerHighest].color, lineWidth: AppLayout.progressRingWidth)
                    .frame(width: outerDiameter, height: outerDiameter)
                    .overlay {
                        AppProgressArc(progress: progress, size: outerDiameter,
                                       strokeWidth: AppLayout.progressRingWidth, color: .primary)
                    }
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
            .allowsHitTesting(false)
        }
    }
}
public extension View {
    func appProgressFill(fraction: Double, progressColor: AppColorToken = .primary, trackColor: AppColorToken = .surfaceContainerHighest) -> some View {
        modifier(AppProgressFill(fraction: fraction, progress: progressColor, track: trackColor))
    }
    func appProgressRing(progress: Double?, diameter: CGFloat = AppLayout.buttonHeight) -> some View {
        modifier(AppProgressRing(progress: progress, diameter: diameter))
    }
}
#Preview { KitPreview { AppProgressBar(fraction: 0.58); AppProgressBar(fraction: nil); AppCircularProgress(); AppIcon(.Download).padding(AppLayout.headingGap).appProgressRing(progress: 0.6) } }

private struct AppProgressColor: ViewModifier {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let color: AppColorToken?
    @ViewBuilder func body(content: Content) -> some View {
        if let color { content.foregroundStyle((color == .primary ? loop.action : theme.colors[color].color)) }
        else { content }
    }
}
