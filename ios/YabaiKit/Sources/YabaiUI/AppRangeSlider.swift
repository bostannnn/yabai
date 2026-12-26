import SwiftUI

public enum AppRangeSliderDefaults {
    public static let handle: CGFloat = 24
    public static let handleRim: CGFloat = 3
    public static let track: CGFloat = 4
    static let shadow: CGFloat = 2
}

public struct AppRangeSlider: View {
    @Binding var values: ClosedRange<Double>
    let label: String; let enabled: Bool; let valueRange: ClosedRange<Double>; let steps: Int; let onValueChangeFinished: (() -> Void)?
    let onCancel: (() -> Void)?
    let boundDescription: ((Bool) -> String)?
    @Environment(\.loopColors) private var loop
    @Environment(\.layoutDirection) private var direction
    @State private var activeUpper: Bool?
    public init(values: Binding<ClosedRange<Double>>, label: String, enabled: Bool = true, valueRange: ClosedRange<Double> = 0...1,
                steps: Int = 0, boundDescription: ((Bool) -> String)? = nil, onCancel: (() -> Void)? = nil,
                onValueChangeFinished: (() -> Void)? = nil) {
        self.onCancel = onCancel; self.boundDescription = boundDescription
        _values = values; self.label = label; self.enabled = enabled; self.valueRange = valueRange; self.steps = max(0, steps); self.onValueChangeFinished = onValueChangeFinished
    }
    private func fraction(_ value: Double) -> Double { valueRange.upperBound > valueRange.lowerBound ? min(1, max(0, (value - valueRange.lowerBound) / (valueRange.upperBound - valueRange.lowerBound))) : 0 }
    private func update(fraction: Double, upper: Bool) {
        var f = min(1, max(0, fraction))
        if steps > 0 { f = (f * (Double(steps) + 1)).rounded() / (Double(steps) + 1) }
        let v = valueRange.lowerBound + f * (valueRange.upperBound - valueRange.lowerBound)
        values = upper ? values.lowerBound...max(values.lowerBound, v) : min(values.upperBound, v)...values.upperBound
    }
    public var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width - AppRangeSliderDefaults.handle)
            let start = fraction(values.lowerBound), end = fraction(values.upperBound)
            let left = direction == .rightToLeft ? 1 - end : start, right = direction == .rightToLeft ? 1 - start : end
            ZStack(alignment: .leading) {
                Capsule().fill(loop.hair)
                    .frame(width: width, height: AppRangeSliderDefaults.track)
                    .overlay(alignment: .leading) {
                        Capsule().fill(loop.action)
                            .frame(width: width * (right - left))
                            .offset(x: width * left)
                    }
                    .padding(.horizontal, AppRangeSliderDefaults.handle / 2)
                thumb(upper: false).offset(x: width * (direction == .rightToLeft ? 1 - start : start))
                thumb(upper: true).offset(x: width * (direction == .rightToLeft ? 1 - end : end))
            }.environment(\.layoutDirection, .leftToRight).frame(height: AppLayout.minimumTouch)
                .contentShape(Rectangle()).modifier(SliderScrub(changed: { x in
                    guard enabled, width > 0 else { return }
                    let physical = (x - AppRangeSliderDefaults.handle / 2) / width
                    let f = direction == .rightToLeft ? 1 - physical : physical
                    if activeUpper == nil {
                        // When overlapped, dragging toward the end selects the upper handle.
                        activeUpper = abs(f - start) == abs(f - end) ? f >= start : abs(f - end) < abs(f - start)
                    }
                    update(fraction: f, upper: activeUpper ?? false)
                }, ended: { _ in
                    if activeUpper != nil { activeUpper = nil; onValueChangeFinished?() }
                }, cancelled: { activeUpper = nil; cancelDrag() }))
        }.frame(height: AppLayout.minimumTouch).opacity(enabled ? 1 : AppLayout.disabledAlpha).disabled(!enabled)
            .accessibilityElement(children: .contain).accessibilityLabel(label)
    }
    package func cancelDrag() { onCancel?() }

    package func adjust(increasing: Bool, upper: Bool) {
        guard enabled else { return }
        let current = upper ? values.upperBound : values.lowerBound
        let next: Double
        if steps > 0, valueRange.upperBound > valueRange.lowerBound {
            let intervals = Double(steps) + 1
            let position = (current - valueRange.lowerBound) * intervals / (valueRange.upperBound - valueRange.lowerBound)
            next = (increasing ? floor(position) + 1 : ceil(position) - 1) / intervals
        } else {
            next = fraction(current) + (increasing ? 0.01 : -0.01)
        }
        update(fraction: next, upper: upper)
        onValueChangeFinished?()
    }

    package func description(upper: Bool) -> String {
        boundDescription?(upper) ?? (upper ? values.upperBound : values.lowerBound).formatted()
    }
    private func thumb(upper: Bool) -> some View {
        Circle().fill(loop.raised)
            .shadow(color: .black.opacity(loop.highContrast ? 0 : 0.18), radius: AppRangeSliderDefaults.shadow)
            .overlay { Circle().strokeBorder(loop.edge) }
            .overlay { Circle().fill(loop.action).padding(AppRangeSliderDefaults.handleRim) }
            .frame(width: AppRangeSliderDefaults.handle, height: AppRangeSliderDefaults.handle)
            .accessibilityElement().accessibilityLabel("\(label), \(upper ? "upper" : "lower") bound")
            .accessibilityValue(description(upper: upper))
            .accessibilityAdjustableAction { change in adjust(increasing: change == .increment, upper: upper) }
            .modifier(AppSliderKeys(enabled: enabled, steps: steps, direction: direction) { delta in
                adjust(increasing: delta > 0, upper: upper)
            })
    }
}
public enum AppHistogramDefaults {
    public static let height: CGFloat = 92
    public static let gap: CGFloat = 4
    public static let cornerRadius: CGFloat = 4
    public static let minBarHeight: CGFloat = 2
}
public struct AppHistogram: View {
    @Environment(\.loopColors) private var loop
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
                context.fill(shape.path(in: rect), with: .color(highlighted?.contains(index) == true ? loop.action : loop.hair))
            }
        }.frame(height: AppHistogramDefaults.height).padding(.horizontal, AppRangeSliderDefaults.handle / 2).accessibilityHidden(true)
    }
}
private struct SliderScaleLayout: Layout {
    let fractions: [Double]
    // Keep each mark under its stop. At large type, move colliding labels to a
    // second line instead of letting the last two numbers run into each other.
    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var result: [CGRect] = []
        for (view, fraction) in zip(subviews, fractions) {
            let size = view.sizeThatFits(.init(width: width, height: nil))
            let x = min(max(0, width - size.width), max(0, (fraction * width - size.width / 2).rounded()))
            var frame = CGRect(origin: CGPoint(x: x, y: 0), size: size)
            for prior in result where prior.insetBy(dx: -AppLayout.smallGap, dy: 0).intersects(frame) {
                frame.origin.y = prior.maxY + AppLayout.tinyGap
            }
            result.append(frame)
        }
        return result
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        return CGSize(width: width, height: frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .init(frame.size))
        }
    }
}
public struct AppSliderScale: View {
    @Environment(\.loopColors) private var loop
    let marks: [(Double, String)]
    public init(marks: [(Double, String)]) { self.marks = marks }
    public var body: some View {
        SliderScaleLayout(fractions: marks.map(\.0)) {
            ForEach(Array(marks.enumerated()), id: \.offset) { _, mark in
                Text(mark.1).loopText(DesignTokens.Typography.labelSmall.adjusted(size: 12)).foregroundStyle(loop.muted).lineLimit(1)
            }
        }.padding(.horizontal, AppRangeSliderDefaults.handle / 2)
    }
}
