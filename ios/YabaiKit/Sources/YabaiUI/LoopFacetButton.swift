import SwiftUI

public enum LoopFacetDefaults {
    public static let gap: CGFloat = 7
    static let corner: CGFloat = 10
    static let check: CGFloat = 15
    static let label = LoopControlType.style(14, AppWeight.strong, -0.2)
}

public struct LoopFacetButton: View {
    @Environment(\.loopColors) private var colors
    private let label: String
    private let selected, enabled: Bool
    private let fill: Bool
    private let count: Int?
    private let onToggle: () -> Void

    public init(_ label: String, selected: Bool, count: Int?, enabled: Bool = true, fill: Bool = false, onToggle: @escaping () -> Void) {
        self.label = label
        self.selected = selected
        self.count = count
        self.fill = fill
        self.enabled = enabled
        self.onToggle = onToggle
    }

    public var body: some View {
        let ink = colors.filterInk(selected: selected)
        let shape = RoundedRectangle(cornerRadius: LoopFacetDefaults.corner)
        AppCoverButton(label, action: onToggle) {
            HStack(spacing: LoopFacetDefaults.gap) {
                Text(label).loopText(LoopFacetDefaults.label)
                    .foregroundStyle(ink.label)
                LoopChoiceEnd(selected: selected, count: count, size: LoopFacetDefaults.check)
            }
            .padding(.horizontal, AppLayout.controlInset)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: AppLayout.buttonHeight)
            .background(selected ? ink.background : colors.soft, in: shape)
            .overlay { if selected { shape.strokeBorder(colors.edge) } }
            .frame(minWidth: AppLayout.minimumTouch, minHeight: AppLayout.iconTouchSize)
        }
        .disabled(!enabled).accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(count.map { appCount(Int32(clamping: $0)) } ?? "")
    }
}
