import SwiftUI

// SwiftUI's foreground style is an opaque brush, not a readable Color. This is
// the kit's colour-valued LocalContentColor: callers can override it, and forms
// can replace its alpha without applying opacity to the caller's controls.
private struct AppContentColorKey: EnvironmentKey { static let defaultValue: Color? = nil }
public extension EnvironmentValues {
    var appContentColor: Color {
        get { self[AppContentColorKey.self] ?? appTheme.colors[.onSurface].color }
        set { self[AppContentColorKey.self] = newValue }
    }
}
public extension View {
    func appContentColor(_ color: Color) -> some View {
        environment(\.appContentColor, color).foregroundStyle(color)
    }
}

public enum AppFormRowDefaults {
    public static let horizontalPadding = AppLayout.inset
    public static let verticalPadding: CGFloat = 6
    public static let controlWidth: CGFloat = 220
    public static let stepperWidth: CGFloat = 160
    public static let stepperButtonSize: CGFloat = 42
    public static let stackBelowWidth: CGFloat = 360
    public static let disabledAlpha = 0.42
}
/// Uses the available inner width, as BoxWithConstraints does after its padding.
private struct FormRowLayout: Layout {
    let stacked: Bool; let controlWidth: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? AppFormRowDefaults.stackBelowWidth
        guard subviews.count == 2 else { return .zero }
        let stack = stacked || width < AppFormRowDefaults.stackBelowWidth
        let label = subviews[0].sizeThatFits(.init(width: stack ? width : max(0, width - controlWidth - AppLayout.gridGap), height: nil))
        let control = subviews[1].sizeThatFits(.init(width: stack ? width : controlWidth, height: nil))
        return CGSize(width: width, height: stack ? label.height + AppLayout.headingGap + control.height : max(label.height, control.height))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let stack = stacked || bounds.width < AppFormRowDefaults.stackBelowWidth
        let labelWidth = stack ? bounds.width : max(0, bounds.width - controlWidth - AppLayout.gridGap)
        let label = subviews[0].sizeThatFits(.init(width: labelWidth, height: nil))
        subviews[0].place(at: CGPoint(x: bounds.minX, y: stack ? bounds.minY : bounds.midY - label.height / 2), proposal: .init(width: labelWidth, height: label.height))
        let control = subviews[1].sizeThatFits(.init(width: stack ? bounds.width : controlWidth, height: nil))
        subviews[1].place(at: CGPoint(x: stack ? bounds.minX : bounds.maxX - controlWidth, y: stack ? bounds.minY + label.height + AppLayout.headingGap : bounds.midY - control.height / 2), proposal: .init(width: stack ? bounds.width : controlWidth, height: control.height))
    }
}
public struct AppFormRow<Control: View>: View {
    @Environment(\.self) private var environment
    private var contentColor: Color { environment.appContentColor }
    let label: String; let supportingText: String?; let enabled: Bool; let stacked: Bool; let controlWidth: CGFloat; let control: Control
    public init(_ label: String, supportingText: String? = nil, enabled: Bool = true, stacked: Bool = false,
                controlWidth: CGFloat = AppFormRowDefaults.controlWidth, @ViewBuilder control: () -> Control) {
        self.label = label; self.supportingText = supportingText; self.enabled = enabled; self.stacked = stacked
        self.controlWidth = controlWidth; self.control = control()
    }
    public var body: some View {
        FormRowLayout(stacked: stacked, controlWidth: controlWidth) {
            VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                Text(label).appTextStyle(DesignTokens.Typography.bodyLarge.adjusted(weight: 500)).lineLimit(2)
                if let supportingText { Text(supportingText).appTextStyle(DesignTokens.Typography.labelMedium).foregroundStyle(contentColor.appReplacingAlpha(0.7, in: environment)).lineLimit(2) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            control.frame(maxWidth: .infinity)
        }.padding(.horizontal, AppFormRowDefaults.horizontalPadding).padding(.vertical, AppFormRowDefaults.verticalPadding)
            .frame(minHeight: AppLayout.rowHeight)
            .appContentColor(enabled ? contentColor : contentColor.appReplacingAlpha(AppFormRowDefaults.disabledAlpha, in: environment))
    }
}
public struct AppChoiceRow<Option: Equatable>: View {
    let label: String; let options: [Option]; let selected: Option; let onSelected: (Option) -> Void; let optionLabel: (Option) -> String
    let supportingText: String?; let enabled: Bool; let stacked: Bool; let controlWidth: CGFloat; let optionIcon: ((Option) -> AnyView)?
    public init(_ label: String, options: [Option], selected: Option, onSelected: @escaping (Option) -> Void,
                optionLabel: @escaping (Option) -> String, supportingText: String? = nil, enabled: Bool = true,
                stacked: Bool = false, controlWidth: CGFloat = AppFormRowDefaults.controlWidth, optionIcon: ((Option) -> AnyView)? = nil) {
        self.label = label; self.options = options; self.selected = selected; self.onSelected = onSelected; self.optionLabel = optionLabel
        self.supportingText = supportingText; self.enabled = enabled; self.stacked = stacked; self.controlWidth = controlWidth; self.optionIcon = optionIcon
    }
    public var body: some View {
        AppFormRow(label, supportingText: supportingText, enabled: enabled, stacked: stacked, controlWidth: controlWidth) {
            AppSegmentedRow {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    AppSegment(optionLabel(option), selected: option == selected, enabled: enabled, iconContent: optionIcon?(option)) { onSelected(option) }
                }
            }
        }
    }
}
public struct AppSliderRow: View {
    @Environment(\.appTheme) private var theme
    let label: String; let valueLabel: String; let slider: AppSlider
    let onStep: ((Int) -> Void)?
    let canDecrease, canIncrease: Bool
    public init(_ label: String, value: Binding<Double>, valueLabel: String, enabled: Bool = true,
                valueRange: ClosedRange<Double> = 0...1, steps: Int = 0, onStep: ((Int) -> Void)? = nil,
                onValueChangeFinished: (() -> Void)? = nil) {
        self.onStep = onStep
        canDecrease = enabled && value.wrappedValue > valueRange.lowerBound
        canIncrease = enabled && value.wrappedValue < valueRange.upperBound
        self.label = label; self.valueLabel = valueLabel
        slider = AppSlider(value: value, label: label, enabled: enabled, valueRange: valueRange, steps: steps, onValueChangeFinished: onValueChangeFinished)
    }
    public var body: some View {
        VStack(spacing: AppLayout.tinyGap) {
            HStack {
                Text(label).appTextStyle(DesignTokens.Typography.bodyLarge.adjusted(weight: 500)); Spacer()
                Text(valueLabel).appTextStyle(DesignTokens.Typography.button).foregroundStyle(theme.colors[.onSurfaceVariant].color)
            }
            HStack(spacing: AppLayout.smallGap) {
                if let onStep {
                    AppIconButton(.Remove, label: "Decrease \(label)", enabled: canDecrease, tonal: true) { onStep(-1) }
                }
                slider
                if let onStep {
                    AppIconButton(.Add, label: "Increase \(label)", enabled: canIncrease, tonal: true) { onStep(1) }
                }
            }
        }.padding(.horizontal, AppFormRowDefaults.horizontalPadding).padding(.vertical, AppFormRowDefaults.verticalPadding)
    }
}
public struct AppStepperRow<Decrement: View, Increment: View>: View {
    let label: String; let valueLabel: String; let supportingText: String?; let enabled: Bool; let canDecrement: Bool; let canIncrement: Bool
    let onDecrement: () -> Void; let onIncrement: () -> Void; let decrementIcon: Decrement; let incrementIcon: Increment
    public init(_ label: String, valueLabel: String, onDecrement: @escaping () -> Void, onIncrement: @escaping () -> Void,
                supportingText: String? = nil, enabled: Bool = true, canDecrement: Bool = true, canIncrement: Bool = true,
                @ViewBuilder decrementIcon: () -> Decrement = { AppIcon(.Remove) }, @ViewBuilder incrementIcon: () -> Increment = { AppIcon(.Add) }) {
        self.label = label; self.valueLabel = valueLabel; self.onDecrement = onDecrement; self.onIncrement = onIncrement
        self.supportingText = supportingText; self.enabled = enabled; self.canDecrement = canDecrement; self.canIncrement = canIncrement
        self.decrementIcon = decrementIcon(); self.incrementIcon = incrementIcon()
    }
    public var body: some View {
        AppFormRow(label, supportingText: supportingText, enabled: enabled, controlWidth: AppFormRowDefaults.stepperWidth) {
            HStack(spacing: AppLayout.smallGap) {
                Button(action: onDecrement) { decrementIcon.frame(width: AppFormRowDefaults.stepperButtonSize, height: AppFormRowDefaults.stepperButtonSize) }
                    .buttonStyle(AppPress(container: .surfaceContainerHighest, foreground: .onSurface)).disabled(!enabled || !canDecrement).accessibilityLabel("Decrease \(label)")
                Text(valueLabel).appTextStyle(DesignTokens.Typography.button).lineLimit(1).frame(maxWidth: .infinity)
                Button(action: onIncrement) { incrementIcon.frame(width: AppFormRowDefaults.stepperButtonSize, height: AppFormRowDefaults.stepperButtonSize) }
                    .buttonStyle(AppPress(container: .surfaceContainerHighest, foreground: .onSurface)).disabled(!enabled || !canIncrement).accessibilityLabel("Increase \(label)")
            }
        }
    }
}
