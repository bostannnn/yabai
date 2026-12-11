import SwiftUI

/// Two independent actions in one selected pill; removing never also opens the facet.
public struct AppRemovableChip: View {
    @Environment(\.appTheme) private var theme
    let label: String
    let onClick: () -> Void
    let onRemove: () -> Void
    public init(_ label: String, onClick: @escaping () -> Void, onRemove: @escaping () -> Void) {
        self.label = label; self.onClick = onClick; self.onRemove = onRemove
    }
    public var body: some View {
        HStack(spacing: AppLayout.headingGap) {
            Button(action: onClick) { Text(label).appTextStyle(AppTypography.chip).lineLimit(1).frame(maxWidth: 200).fixedSize(horizontal: true, vertical: false) }
                .buttonStyle(.plain)
            AppIconButton(.Close, label: "Remove \(label)", size: AppLayout.smallIcon, iconSize: AppLayout.smallIcon, action: onRemove)
        }.padding(.horizontal, AppLayout.gridGap).frame(height: AppLayout.chipHeight)
            .foregroundStyle(theme.colors[.onPrimaryContainer].color)
            .background(theme.colors[.primaryContainer].color, in: Capsule())
    }
}
