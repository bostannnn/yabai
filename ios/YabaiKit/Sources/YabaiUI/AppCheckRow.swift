import SwiftUI

public enum AppCheckRowDefaults {
    public static let height: CGFloat = 60
    public static let indentedHeight: CGFloat = 52
    public static let indent: CGFloat = 26
    public static let gap: CGFloat = 14
    static let verticalPadding: CGFloat = 7
    public static let barInset: CGFloat = 6
    public static let barPadding: CGFloat = 10
    public static let endRoom: CGFloat = 104
}

public struct AppCheckBox: View {
    let checked: Bool
    public init(checked: Bool) { self.checked = checked }
    public var body: some View { LoopCheckMark(checked: checked) }
}

public struct AppCheckRow<Jackets: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.loopColors) private var colors
    private let label: String
    private let checked, indent, enabled: Bool
    private let supporting: String?
    private let share: Double?
    private let found: Range<Int>?
    private let jackets: Jackets
    private let onLongClick: (() -> Void)?
    private let onClick: () -> Void

    public init(_ label: String, checked: Bool, count: Int32? = nil, supporting: String? = nil,
                share: Double? = nil, indent: Bool = false, enabled: Bool = true, found: Range<Int>? = nil,
                onLongClick: (() -> Void)? = nil, @ViewBuilder jackets: () -> Jackets = { EmptyView() },
                onClick: @escaping () -> Void) {
        self.label = label
        self.checked = checked
        self.supporting = supporting ?? count.map(appCount)
        self.share = share
        self.indent = indent
        self.enabled = enabled
        self.found = found
        self.jackets = jackets()
        self.onLongClick = onLongClick
        self.onClick = onClick
    }

    /// The search model supplies a half-open range of UTF-16 offsets.
    private var name: AttributedString {
        var text = AttributedString(label)
        if let found, !found.isEmpty, found.lowerBound >= 0, found.upperBound <= label.utf16.count,
           let range = Range(NSRange(location: found.lowerBound, length: found.count), in: label),
           let marked = Range(range, in: text) {
            text[marked].foregroundColor = colors.action
        }
        return text
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.tinyGap))
            : AnyLayout(HStackLayout(spacing: AppCheckRowDefaults.gap))
        AppValueAction(onClick: onClick, onLongClick: enabled ? onLongClick : nil) {
            HStack(spacing: AppCheckRowDefaults.gap) {
                jackets.accessibilityHidden(true)
                layout {
                    Text(name).loopText(LoopJacketDefaults.name)
                        .foregroundStyle(checked ? colors.action : colors.onBackground)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let supporting {
                        Text(supporting).loopText(LoopControlType.caption)
                            .monospacedDigit().foregroundStyle(colors.muted)
                    }
                }
                AppCheckBox(checked: checked)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, AppCheckRowDefaults.verticalPadding)
            .padding(.leading, share == nil ? 0 : AppCheckRowDefaults.barPadding)
            .frame(minHeight: indent ? AppCheckRowDefaults.indentedHeight : AppCheckRowDefaults.height)
            .background(alignment: .leading) {
                if let share {
                    GeometryReader { proxy in
                        let room = max(0, proxy.size.width - AppCheckRowDefaults.endRoom)
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusInner)
                            .fill(colors.soft).frame(width: room * min(1, max(0, share)))
                    }.padding(.vertical, AppCheckRowDefaults.barInset)
                }
            }
            .padding(.leading, indent ? AppCheckRowDefaults.indent : 0)
            .contentShape(Rectangle())
        }
        .disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
        .accessibilityLabel(label + (supporting.map { ", " + $0 } ?? ""))
        .accessibilityValue(checked ? "Checked" : "Unchecked")
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}
