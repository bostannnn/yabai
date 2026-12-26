import SwiftUI

public struct AppCheckbox: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let checked: Bool; let label: String; let enabled: Bool; let onCheckedChange: ((Bool) -> Void)?
    public init(checked: Bool, label: String, enabled: Bool = true, onCheckedChange: ((Bool) -> Void)?) {
        self.checked = checked; self.label = label; self.enabled = enabled; self.onCheckedChange = onCheckedChange
    }
    private var mark: some View { LoopCheckMark(checked: checked) }
    public var body: some View {
        Group {
            if let onCheckedChange {
                Button { onCheckedChange(!checked) } label: { mark.frame(width: AppLayout.iconButtonSize, height: AppLayout.iconButtonSize) }.buttonStyle(.plain)
            } else { mark.accessibilityHidden(true) }
        }.disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
            .accessibilityLabel(label).accessibilityValue(checked ? "Checked" : "Unchecked")
    }
}
package extension View {
    func appAccessibleSwitch(_ label: String, isOn: Binding<Bool>, enabled: Bool) -> some View {
        accessibilityRepresentation { Toggle(label, isOn: isOn).disabled(!enabled) }
    }
}

public struct AppSwitch: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let checked: Bool; let label: String; let enabled: Bool; let onCheckedChange: ((Bool) -> Void)?
    public init(checked: Bool, label: String, enabled: Bool = true, onCheckedChange: ((Bool) -> Void)?) {
        self.checked = checked; self.label = label; self.enabled = enabled; self.onCheckedChange = onCheckedChange
    }

    private var mark: some View {
        Capsule().fill(checked ? loop.action : loop.onBackground.opacity(0.22))
            .frame(width: 47, height: 28)
            .overlay(alignment: .leading) {
                if checked {
                    LoopGlyph("check", size: 13, stroke: 3).foregroundStyle(loop.onAction).padding(.leading, 8)
                }
            }
            .overlay(alignment: checked ? .trailing : .leading) {
                Circle().fill(checked ? loop.onAction : Color.white).frame(width: 22, height: 22)
                    .shadow(color: Color.black.opacity(0.2), radius: 2, y: 1).padding(3)
            }
            .overlay { if loop.highContrast { Capsule().strokeBorder(loop.onBackground, lineWidth: 1) } }
            .animation(reduceMotion ? nil : AppMotion.effects, value: checked)
    }
    public var body: some View {
        if let change = onCheckedChange {
            Button(action: { change(!checked) }) { mark.frame(height: 44).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .appAccessibleSwitch(label, isOn: Binding(get: { checked }, set: { change($0) }), enabled: enabled)
                .disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
        } else {
            mark.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
/// Both slider types map physical keys using the caller's layout direction, before the
/// track is drawn in left-to-right coordinates. Vertical keys always follow value order.
func appSliderDelta(key: KeyEquivalent, steps: Int, direction: LayoutDirection) -> Double? {
    let step = steps > 0 ? 1 / (Double(steps) + 1) : 0.01
    switch key {
    case .upArrow: return step
    case .downArrow: return -step
    case .rightArrow: return direction == .rightToLeft ? -step : step
    case .leftArrow: return direction == .rightToLeft ? step : -step
    default: return nil
    }
}

struct AppSliderKeys: ViewModifier {
    let enabled: Bool
    let steps: Int
    let direction: LayoutDirection
    let adjust: (Double) -> Void
    func body(content: Content) -> some View {
        content.focusable(enabled)
            .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow]) { press in
                guard enabled, press.modifiers.isDisjoint(with: [.command, .option, .control]),
                      let delta = appSliderDelta(key: press.key, steps: steps, direction: direction)
                else { return .ignored }
                adjust(delta)
                return .handled
            }
    }
}

struct SliderScrub: ViewModifier {
    let changed: (CGFloat) -> Void
    let ended: (CGFloat) -> Void
    let cancelled: () -> Void
    @State private var axis = AppScrubDirection.undecided

    static func direction(_ axis: AppScrubDirection, from start: CGPoint, to point: CGPoint) -> AppScrubDirection {
        guard axis == .undecided else { return axis }
        let dx = abs(point.x - start.x), dy = abs(point.y - start.y)
        guard hypot(dx, dy) >= AppLayout.actionGap else { return .undecided }
        return dx > dy ? .horizontal : .vertical
    }

    func body(content: Content) -> some View {
        content.modifier(AppHorizontalScrub(began: { _ in axis = .undecided }, moved: { start, point in
            axis = Self.direction(axis, from: start, to: point)
            if axis == .horizontal { changed(point.x) }
            return axis
        }, ended: { point in
            if axis == .undecided { changed(point.x) }
            ended(point.x)
        }, cancelled: cancelled))
    }
}

public struct AppSlider: View {
    @Binding var value: Double
    let label: String; let range: ClosedRange<Double>; let steps: Int; let enabled: Bool
    let onValueChangeFinished: (() -> Void)?
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.layoutDirection) private var direction
    public init(value: Binding<Double>, label: String, enabled: Bool = true, valueRange: ClosedRange<Double> = 0...1,
                steps: Int = 0, onValueChangeFinished: (() -> Void)? = nil) {
        _value = value; self.label = label; self.enabled = enabled; range = valueRange; self.steps = max(0, steps)
        self.onValueChangeFinished = onValueChangeFinished
    }
    private var fraction: Double { range.upperBound > range.lowerBound ? min(1, max(0, (value - range.lowerBound) / (range.upperBound - range.lowerBound))) : 0 }
    private func update(_ fraction: Double) {
        var f = min(1, max(0, fraction))
        if steps > 0 { f = (f * (Double(steps) + 1)).rounded() / (Double(steps) + 1) }
        value = range.lowerBound + f * (range.upperBound - range.lowerBound)
    }
    private var readerValue: String?
    package func readerStyle(valueLabel: String) -> Self {
        var slider = self
        slider.readerValue = valueLabel
        return slider
    }
    private var hitHeight: CGFloat { readerValue == nil ? AppLayout.iconButtonSize : 44 }
    private var handleWidth: CGFloat { readerValue == nil ? AppLayout.sliderHandleWidth : 11 }
    private var trackHeight: CGFloat { readerValue == nil ? AppLayout.sliderTrackHeight : 3 }
    public var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width - handleWidth)
            let x = width * (direction == .rightToLeft ? 1 - fraction : fraction)
            ZStack(alignment: .leading) {
                Capsule().fill(readerValue == nil ? theme.colors[.surfaceContainerHighest].color : loop.onBackground.opacity(0.18)).frame(height: trackHeight)
                Capsule().fill(loop.action).frame(width: proxy.size.width * fraction, height: trackHeight)
                    .frame(maxWidth: .infinity, alignment: direction == .rightToLeft ? .trailing : .leading)
                if readerValue != nil {
                    RoundedRectangle(cornerRadius: 5).fill(loop.action)
                        .frame(width: handleWidth, height: 20)
                        .background { RoundedRectangle(cornerRadius: 8).fill(loop.raised).padding(-3) }
                        .offset(x: x)
                } else {
                    RoundedRectangle(cornerRadius: AppLayout.sliderHandleRadius).fill(theme.colors[.onSurface].color)
                        .frame(width: handleWidth, height: AppLayout.sliderHandleHeight).offset(x: x)
                }
                // All drawing and pointer locations use physical left-to-right coordinates.
                // The caller's direction is applied once, in x and the fill alignment above.
            }.environment(\.layoutDirection, .leftToRight)
                .frame(height: hitHeight).contentShape(Rectangle())
                .modifier(SliderScrub(changed: { x in
                    guard enabled, width > 0 else { return }
                    let f = (x - handleWidth / 2) / width
                    update(direction == .rightToLeft ? 1-f : f)
                }, ended: { _ in if enabled && width > 0 { onValueChangeFinished?() } }, cancelled: {}))
        }.frame(height: hitHeight).opacity(enabled ? 1 : AppLayout.disabledAlpha)
            .accessibilityElement().accessibilityLabel(label).accessibilityValue(readerValue ?? value.formatted())
            .accessibilityAdjustableAction { direction in
                guard enabled else { return }
                let step = steps > 0 ? 1 / (Double(steps) + 1) : 0.01
                update(fraction + (direction == .increment ? step : -step)); onValueChangeFinished?()
            }.disabled(!enabled)
            .modifier(AppSliderKeys(enabled: enabled, steps: steps, direction: direction) { delta in
                update(fraction + delta); onValueChangeFinished?()
            })
    }
}
public struct AppRoundCheck: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let checked: Bool; let size: CGFloat; let ringColor: AppColorToken; let ringBackdrop: AppColorToken?; let overCover: Bool
    public init(checked: Bool, size: CGFloat = AppLayout.roundCheckSize, ringColor: AppColorToken = .outline, ringBackdrop: AppColorToken? = nil, overCover: Bool = false) {
        self.checked = checked; self.size = size; self.ringColor = ringColor; self.ringBackdrop = ringBackdrop; self.overCover = overCover
    }
    public var body: some View {
        Circle().fill(loop.action.opacity(checked ? 1 : 0))
            .background { if let backdrop { Circle().fill(backdrop) } }
            .overlay { Circle().strokeBorder(ring.opacity(checked ? 0 : 1), lineWidth: AppLayout.progressRingWidth) }
            .overlay { LoopGlyph("check", size: size * 0.62, stroke: 2.7).foregroundStyle(loop.onAction).opacity(checked ? 1 : 0) }
            .frame(width: size, height: size).accessibilityHidden(true)
            .animation(reduceMotion ? nil : AppMotion.effects, value: checked)
    }
    // A jacket can be any colour: a white ring over a light shade reads on all of them.
    private var ring: Color {
        overCover ? .white.opacity(0.92) : ringColor == .outline ? loop.emptyCheckRing : theme.colors[ringColor].color
    }
    private var backdrop: Color? { overCover ? .black.opacity(0.4) : ringBackdrop.map { theme.colors[$0].color } }
}
#Preview { KitPreview { HStack { AppCheckbox(checked: true, label: "Selected", onCheckedChange: { _ in }); AppSwitch(checked: false, label: "Sync", onCheckedChange: { _ in }); AppRoundCheck(checked: false); AppRoundCheck(checked: true) }; AppSlider(value: .constant(0.6), label: "Cover size") } }
