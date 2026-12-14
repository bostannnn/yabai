import SwiftUI

public struct AppFacetValueRow: View {
    @Environment(\.appTheme) private var theme
    let label: String; let count: Int?; let checked: Bool; let marked: Range<Int>?; let round: Bool; let onLongClick: (() -> Void)?; let onClick: () -> Void
    public init(_ label: String, count: Int?, checked: Bool, marked: Range<Int>? = nil, round: Bool = true, onLongClick: (() -> Void)? = nil, onClick: @escaping () -> Void) {
        self.label = label; self.count = count; self.checked = checked; self.marked = marked; self.round = round; self.onLongClick = onLongClick; self.onClick = onClick
    }
    public var body: some View {
        AppValueAction(onClick: onClick, onLongClick: onLongClick) {
            HStack(spacing: AppLayout.controlInset) {
                if !round { AppCheckBox(checked: checked) }
                AppMarkedText(label, ranges: marked.map { [$0] } ?? []).lineLimit(round ? 1 : 2).frame(maxWidth: .infinity, alignment: .leading)
                if let count { Text(round ? String(count) : appCount(Int32(clamping: count))).appTextStyle(DesignTokens.Typography.labelMedium).monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color) }
                if round { AppRoundCheck(checked: checked) }
            }.padding(.horizontal, AppLayout.inset).frame(minHeight: AppSettingsDefaults.sheetValueHeight).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(theme.colors[.onSurface].color)
            .accessibilityValue(checked ? "Checked" : "Unchecked").accessibilityAddTraits(checked ? .isSelected : [])
    }
}
