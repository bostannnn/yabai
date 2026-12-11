import SwiftUI

public struct AppRangeSlider: View {
    @Binding var values: ClosedRange<Double>
    let label: String; let enabled: Bool; let valueRange: ClosedRange<Double>; let steps: Int; let onValueChangeFinished: (() -> Void)?
    @Environment(\.appTheme) private var theme
    @Environment(\.layoutDirection) private var direction
    @State private var activeUpper: Bool?
    @GestureState private var tracking = false
    public init(values: Binding<ClosedRange<Double>>, label: String, enabled: Bool = true, valueRange: ClosedRange<Double> = 0...1,
                steps: Int = 0, onValueChangeFinished: (() -> Void)? = nil) {
        _values = values; self.label = label; self.enabled = enabled; self.valueRange = valueRange; self.steps = max(0, steps); self.onValueChangeFinished = onValueChangeFinished
    }
    private func fraction(_ value: Double) -> Double { valueRange.upperBound > valueRange.lowerBound ? min(1, max(0, (value - valueRange.lowerBound) / (valueRange.upperBound - valueRange.lowerBound))) : 0 }
    private func update(fraction: Double, upper: Bool) {
        var f = min(1, max(0, fraction))
        if steps > 0 { f = (f * Double(steps + 1)).rounded() / Double(steps + 1) }
        let v = valueRange.lowerBound + f * (valueRange.upperBound - valueRange.lowerBound)
        values = upper ? values.lowerBound...max(values.lowerBound, v) : min(values.upperBound, v)...values.upperBound
    }
    public var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width - AppLayout.sliderHandleWidth)
            let start = fraction(values.lowerBound), end = fraction(values.upperBound)
            let left = direction == .rightToLeft ? 1 - end : start, right = direction == .rightToLeft ? 1 - start : end
            ZStack(alignment: .leading) {
                Capsule().fill(theme.colors[.surfaceContainerHighest].color).frame(height: AppLayout.sliderTrackHeight)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(theme.colors[.primary].color).frame(width: proxy.size.width * (right - left)).offset(x: proxy.size.width * left)
                    }.clipShape(Capsule())
                thumb(upper: false).offset(x: width * (direction == .rightToLeft ? 1 - start : start))
                thumb(upper: true).offset(x: width * (direction == .rightToLeft ? 1 - end : end))
            }.environment(\.layoutDirection, .leftToRight).frame(height: AppLayout.iconButtonSize)
                .contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).updating($tracking) { _, flag, _ in flag = true }.onChanged { event in
                    guard enabled, width > 0 else { return }
                    let physical = (event.location.x - AppLayout.sliderHandleWidth / 2) / width
                    let f = direction == .rightToLeft ? 1 - physical : physical
                    if activeUpper == nil {
                        // When overlapped, dragging toward the end selects the upper handle.
                        activeUpper = abs(f - start) == abs(f - end) ? f >= start : abs(f - end) < abs(f - start)
                    }
                    update(fraction: f, upper: activeUpper ?? false)
                }.onEnded { _ in if activeUpper != nil { activeUpper = nil; onValueChangeFinished?() } })
        }.frame(height: AppLayout.iconButtonSize).opacity(enabled ? 1 : AppLayout.disabledAlpha).disabled(!enabled)
            .accessibilityElement(children: .contain).accessibilityLabel(label)
            .onChange(of: tracking) { _, value in if !value { activeUpper = nil } }
    }
    private func adjust(_ delta: Double, upper: Bool) {
        guard enabled else { return }
        update(fraction: fraction(upper ? values.upperBound : values.lowerBound) + delta, upper: upper); onValueChangeFinished?()
    }
    private func thumb(upper: Bool) -> some View {
        RoundedRectangle(cornerRadius: AppLayout.sliderHandleRadius).fill(theme.colors[.onSurface].color)
            .frame(width: AppLayout.sliderHandleWidth, height: AppLayout.sliderHandleHeight)
            .accessibilityElement().accessibilityLabel("\(label), \(upper ? "upper" : "lower") bound")
            .accessibilityValue((upper ? values.upperBound : values.lowerBound).formatted())
            .accessibilityAdjustableAction { change in adjust((change == .increment ? 1 : -1) * (steps > 0 ? 1 / Double(steps + 1) : 0.01), upper: upper) }
            #if os(macOS)
            .focusable(enabled).onMoveCommand { command in
                let step = steps > 0 ? 1 / Double(steps + 1) : 0.01
                switch command {
                case .up: adjust(step, upper: upper)
                case .down: adjust(-step, upper: upper)
                case .right: adjust(direction == .rightToLeft ? -step : step, upper: upper)
                case .left: adjust(direction == .rightToLeft ? step : -step, upper: upper)
                @unknown default: break
                }
            }
            #endif
    }
}
public enum AppHistogramDefaults {
    public static let height: CGFloat = 56
    public static let gap: CGFloat = 2
    public static let cornerRadius: CGFloat = 3
    public static let minBarHeight: CGFloat = 2
}
public struct AppHistogram: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.layoutDirection) private var direction
    let counts: [Int]; let highlighted: ClosedRange<Int>?
    public init(counts: [Int], highlighted: ClosedRange<Int>?) { self.counts = counts; self.highlighted = highlighted }
    public var body: some View {
        Canvas { context, size in
            guard let maxCount = counts.max(), maxCount > 0 else { return }
            let tallest = sqrt(Double(maxCount)), gap = AppHistogramDefaults.gap
            let width = (size.width - gap * CGFloat(counts.count - 1)) / CGFloat(counts.count)
            for (index, count) in counts.enumerated() where count > 0 && width > 0 {
                let height = max(AppHistogramDefaults.minBarHeight, size.height * sqrt(Double(count)) / tallest)
                let slot = direction == .rightToLeft ? counts.count - 1 - index : index
                let rect = CGRect(x: CGFloat(slot) * (width + gap), y: size.height - height, width: width, height: height)
                let shape = UnevenRoundedRectangle(topLeadingRadius: AppHistogramDefaults.cornerRadius, topTrailingRadius: AppHistogramDefaults.cornerRadius)
                context.fill(shape.path(in: rect), with: .color(theme.colors[highlighted?.contains(index) == true ? .primary : .outlineVariant].color))
            }
        }.frame(height: AppHistogramDefaults.height).padding(.horizontal, AppLayout.sliderHandleWidth / 2).accessibilityHidden(true)
    }
}
private struct SliderScaleLayout: Layout {
    let fractions: [Double]
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: subviews.map { $0.sizeThatFits(.init(width: proposal.width, height: nil)).height }.max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, view) in subviews.enumerated() where fractions.indices.contains(index) {
            let size = view.sizeThatFits(.init(width: bounds.width, height: nil))
            let fraction = fractions[index]
            let x = min(max(0, bounds.width - size.width), max(0, floor(fraction * bounds.width - size.width / 2 + 0.5)))
            view.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY), proposal: .init(size))
        }
    }
}
public struct AppSliderScale: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.layoutDirection) private var direction
    let marks: [(Double, String)]
    public init(marks: [(Double, String)]) { self.marks = marks }
    public var body: some View {
        SliderScaleLayout(fractions: marks.map(\.0)) {
            ForEach(Array(marks.enumerated()), id: \.offset) { _, mark in
                Text(mark.1).appTextStyle(DesignTokens.Typography.labelSmall.adjusted(size: 12)).foregroundStyle(theme.colors[.onSurfaceVariant].color).lineLimit(1)
            }
        }.padding(.horizontal, AppLayout.sliderHandleWidth / 2)
    }
}
