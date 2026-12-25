import SwiftUI

public enum AppCheckRowDefaults {
    // layout.md's one phone row family overrides the Android facet's 44/40.
    public static let height = AppSettingsDefaults.sheetValueHeight
    public static let indentedHeight = AppSettingsDefaults.sheetValueHeight
    public static let indent: CGFloat = 26
    public static let gap: CGFloat = 14
    public static let boxSize: CGFloat = 20
    public static let boxCorner: CGFloat = 5
    public static let boxEdge: CGFloat = 1.5
    public static let checkSize: CGFloat = 16
    public static let barInset: CGFloat = 6
    public static let barPadding: CGFloat = 8
    public static let countRoom: CGFloat = 40
}
public struct AppCheckBox: View {
    let checked: Bool
    public init(checked: Bool) { self.checked = checked }
    public var body: some View { LoopCheckMark(checked: checked) }
}
public struct AppCheckRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.loopColors) private var colors
    @Environment(\.appTheme) private var theme
    let label: String; let checked: Bool; let count: Int32?; let share: Double?; let indent: Bool; let onLongClick: (() -> Void)?; let onClick: () -> Void
    public init(_ label: String, checked: Bool, count: Int32? = nil, share: Double? = nil, indent: Bool = false, onLongClick: (() -> Void)? = nil, onClick: @escaping () -> Void) {
        self.label = label; self.checked = checked; self.count = count; self.share = share; self.indent = indent; self.onLongClick = onLongClick; self.onClick = onClick
    }
    public var body: some View {
        AppValueAction(onClick: onClick, onLongClick: onLongClick) {
            HStack(spacing: AppCheckRowDefaults.gap) {
                Text(label).loopText(LoopControlType.row)
                    .foregroundStyle(checked ? colors.action : colors.onBackground)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                if let count { Text(appCount(count)).appTextStyle(DesignTokens.Typography.labelMedium.adjusted(size: 13, weight: AppWeight.supporting)).monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color) }
                AppCheckBox(checked: checked)
            }.padding(.leading, (indent ? AppCheckRowDefaults.indent : 0) + (share == nil ? 0 : AppCheckRowDefaults.barPadding))
                .frame(minHeight: indent ? AppCheckRowDefaults.indentedHeight : AppCheckRowDefaults.height)
                .background(alignment: .leading) {
                    if let share {
                        GeometryReader { proxy in
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusInner).fill(theme.colors[.surfaceContainerLow].color)
                                .frame(width: max(0, proxy.size.width - (indent ? AppCheckRowDefaults.indent : 0) - AppCheckRowDefaults.countRoom) * min(1, max(0, share)))
                                .padding(.leading, indent ? AppCheckRowDefaults.indent : 0).padding(.vertical, AppCheckRowDefaults.barInset)
                        }
                    }
                }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityValue(checked ? "Checked" : "Unchecked").accessibilityAddTraits(checked ? .isSelected : [])
    }
}
