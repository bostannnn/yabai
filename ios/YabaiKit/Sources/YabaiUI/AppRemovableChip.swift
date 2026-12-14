import SwiftUI

/// Two independent actions in one selected pill; removing never also opens the facet.
public struct AppRemovableChip: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let onClick: () -> Void
    let onRemove: () -> Void
    public init(_ label: String, onClick: @escaping () -> Void, onRemove: @escaping () -> Void) {
        self.label = label; self.onClick = onClick; self.onRemove = onRemove
    }
    public var body: some View {
        HStack(spacing: .zero) {
            Button(action: onClick) { Text(label).appTextStyle(AppTypography.chip).lineLimit(1).frame(maxWidth: 200).fixedSize(horizontal: true, vertical: false)
                .padding(.leading, AppLayout.gridGap).frame(minHeight: AppLayout.iconTouchSize).contentShape(Rectangle()) }
                .buttonStyle(.plain)
            AppIconButton(.Close, label: "Remove \(label)", size: AppLayout.iconTouchSize, iconSize: AppLayout.smallIcon, action: onRemove)
        }
            .foregroundStyle(colors.action)
            .background(colors.wash, in: Capsule())
    }
}
