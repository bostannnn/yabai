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
        let ink = colors.filterInk(selected: true)
        HStack(spacing: .zero) {
            Button(action: onClick) {
                Text(label).loopText(LoopFacetDefaults.label).lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.leading, AppLayout.gridGap)
                    .frame(minWidth: AppLayout.minimumTouch, minHeight: AppLayout.minimumTouch)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button(action: onRemove) {
                AppIcon(.Close, size: AppLayout.chipCloseIcon)
                    .frame(width: AppLayout.minimumTouch, height: AppLayout.minimumTouch)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Remove \(label)")
        }
        .foregroundStyle(ink.label)
        .background {
            Capsule().fill(ink.background).overlay { Capsule().strokeBorder(colors.edge) }
                .padding(.vertical, (AppLayout.minimumTouch - AppLayout.buttonHeight) / 2)
        }
    }
}
