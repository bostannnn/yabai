import SwiftUI

public struct LoopViewTab: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let selected: Bool
    let action: () -> Void

    public init(_ label: String, selected: Bool, action: @escaping () -> Void) {
        self.label = label
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(label).loopText(LoopControlType.hint.adjusted(weight: selected ? AppWeight.heavy : 690))
                .frame(minWidth: AppLayout.iconTouchSize, minHeight: AppLayout.iconTouchSize)
                .overlay(alignment: .bottom) {
                    if selected { Capsule().fill(colors.action).frame(height: 3) }
                }.contentShape(Rectangle())
        }.buttonStyle(AppPress(contentColor: selected ? colors.action : colors.muted))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension LoopColors {
    var emptyCheckRing: Color {
        onBackground.opacity(highContrast ? 1 : self == Self.palettes[.detective] ? 0.55 : 0.52)
    }
}

struct LoopCheckMark: View {
    @Environment(\.loopColors) private var colors
    let checked: Bool
    var body: some View {
        Circle().fill(checked ? colors.action : Color.clear).frame(width: 24, height: 24)
            .overlay {
                if !checked {
                    Circle().strokeBorder(colors.emptyCheckRing,
                                          lineWidth: colors.highContrast ? 2 : 1.5)
                }
            }
            .overlay { if checked { LoopGlyph("check", size: 16, stroke: 2.7).foregroundStyle(colors.onAction) } }
            .accessibilityHidden(true)
    }
}

public struct LoopCheckButton: View {
    let checked: Bool
    let label: String
    let enabled: Bool
    let action: () -> Void

    public init(checked: Bool, label: String, enabled: Bool, action: @escaping () -> Void) {
        self.checked = checked
        self.label = label
        self.enabled = enabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            LoopCheckMark(checked: checked)
                .frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!enabled)
            .accessibilityLabel(label)
            .accessibilityValue(checked ? "Checked" : "Unchecked")
            .accessibilityAddTraits(checked ? .isSelected : [])
    }
}
