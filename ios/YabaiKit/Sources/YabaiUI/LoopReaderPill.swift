import SwiftUI

package struct LoopReaderPill: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let icon: AppIcons
    let action: () -> Void

    package init(_ label: String, icon: AppIcons, action: @escaping () -> Void) {
        self.label = label
        self.icon = icon
        self.action = action
    }

    package var body: some View {
        Button(action: action) {
            HStack(spacing: AppLayout.headingGap) {
                AppIcon(icon, size: 19).foregroundStyle(colors.action).accessibilityHidden(true)
                Text(label).loopText(DesignTokens.Typography.button.adjusted(weight: AppWeight.strong))
                    .foregroundStyle(colors.onBackground)
            }
            .padding(.horizontal, AppLayout.inset)
            .frame(minWidth: AppLayout.minimumTouch, minHeight: LoopReaderLayout.pillHeight)
            .modifier(LoopReaderMaterial(ground: colors.background, ink: colors.onBackground))
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPress(contentColor: colors.onBackground))
        .accessibilityLabel(label)
    }
}
