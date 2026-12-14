/// Locale.US grouping, including negative values; no locale-sensitive NumberFormatter state.
/// Only this pure function is slice 47. The tab-pill view belongs to part 2.
public func appCount(_ count: Int32) -> String {
    let digits = Array(String(count.magnitude))
    var result = count < 0 ? "-" : ""
    for (index, digit) in digits.enumerated() {
        if index > 0 && (digits.count - index).isMultiple(of: 3) { result.append(",") }
        result.append(digit)
    }
    return result
}

import SwiftUI

public enum AppTabPillDefaults {
    public static let height: CGFloat = 36
    public static let horizontalPadding: CGFloat = 16
    public static let countGap: CGFloat = 6
    public static let countAlpha = 0.8
}
public struct AppTabPill: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String; let selected: Bool; let count: Int32?; let onClick: () -> Void
    public init(_ label: String, selected: Bool, count: Int32? = nil, onClick: @escaping () -> Void) {
        self.label = label; self.selected = selected; self.count = count; self.onClick = onClick
    }
    public var body: some View {
        Button(action: onClick) {
            HStack(spacing: AppTabPillDefaults.countGap) {
                Text(label).appTextStyle(DesignTokens.Typography.button.adjusted(size: 14, weight: 600)).lineLimit(1)
                if let count { Text(appCount(count)).appTextStyle(DesignTokens.Typography.labelMedium.adjusted(size: 12, weight: 400)).monospacedDigit().opacity(AppTabPillDefaults.countAlpha) }
            }.padding(.horizontal, AppTabPillDefaults.horizontalPadding).frame(minHeight: AppTabPillDefaults.height)
                .foregroundStyle(theme.colors[selected ? .onSurface : .onSurfaceVariant].color)
                .background(theme.colors[.surfaceContainerHigh].color.opacity(selected ? 1 : 0), in: Capsule())
        }.buttonStyle(AppPress()).accessibilityAddTraits(selected ? .isSelected : [])
            .animation(reduceMotion ? nil : AppMotion.effects, value: selected)
    }
}
