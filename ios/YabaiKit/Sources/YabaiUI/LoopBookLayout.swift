import SwiftUI

/// The details panel uses the same inset for its jacket, facts and pinned action.
package enum LoopBookLayout {
    package static let inset = LoopControlType.inset
    package static let sectionGap: CGFloat = 18
    package static let factColumn: CGFloat = 105
    package static let factHeight: CGFloat = 43
    package static let title = AppTextStyle(size: 40, lineHeight: 40, weight: 550,
        letterSpacingEm: -1.45 / 40, family: .book, group: "Loop")
    package static let synopsis = AppTextStyle(size: 21, lineHeight: 28, weight: 420,
        letterSpacingEm: -0.01, family: .book, group: "Loop")
    package static let overline = LoopControlType.style(13, 690, -0.25)
    package static let byline = LoopControlType.style(16, 510, -0.3)
    package static let link = LoopControlType.style(13, 640, -0.32)
    package static let label = LoopControlType.style(14, 540, -0.3)
    package static let fact = LoopControlType.style(14, 690, -0.3)
    package static let heading = LoopControlType.style(20, 790, -0.8)
    package static let percentage = LoopControlType.style(22, 800, -0.75)
    package static let sectionTitleGap: CGFloat = 8
}

extension EnvironmentValues {
    @Entry package var loopBookSheet = false
    @Entry package var bookFactLinks = false
}

/// Direction and layout are independent preferences of the selected series.
package struct LoopBookChoice: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let icon: AppIcons
    let selected: Bool
    let action: () -> Void
    package init(_ label: String, icon: AppIcons, selected: Bool, action: @escaping () -> Void) {
        self.label = label
        self.icon = icon
        self.selected = selected
        self.action = action
    }

    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        AppCoverButton(label, action: action) {
            HStack(spacing: 8) {
                AppIcon(icon, size: 19).accessibilityHidden(true)
                Text(label).loopText(LoopBookLayout.fact).multilineTextAlignment(.center)
            }
            .foregroundStyle(selected ? colors.action : colors.onBackground)
            .padding(.horizontal, 6).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(selected ? colors.wash : colors.soft, in: shape)
            .overlay { if selected || colors.highContrast { shape.strokeBorder(selected ? colors.edge : colors.hair) } }
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}
