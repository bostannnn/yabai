import SwiftUI

public enum AppBookRowDefaults {
    public static let coverWidth: CGFloat = 40
    public static let largeCoverWidth: CGFloat = 50
    public static let numberWidth: CGFloat = 24
    public static let coverGap: CGFloat = 14
    public static let cornerRadius = DesignTokens.Radius.radiusControl
    public static let contentPadding = EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0)
    public static let titleStyle = AppMaterialTypography.titleSmall.adjusted(size: 15)
    public static let lineStyle = DesignTokens.Typography.bodySmall.adjusted(size: 13, lineHeight: 18)
}
public struct AppBookRow<Cover: View, Supporting: View, Trailing: View, Leading: View>: View {
    let titleStyle: AppTextStyle
    let coverWidth: CGFloat
    let titleLineLimit: Int?
    let highlight: String?
    let title: String; let onClick: (() -> Void)?; let contentPadding: EdgeInsets
    let cover: Cover; let supporting: Supporting; let trailing: Trailing; let leading: Leading
    public init(_ title: String, titleStyle: AppTextStyle = AppBookRowDefaults.titleStyle, onClick: (() -> Void)? = nil, contentPadding: EdgeInsets = AppBookRowDefaults.contentPadding,
                coverWidth: CGFloat = AppBookRowDefaults.coverWidth, titleLineLimit: Int? = 1, highlight: String? = nil,
                @ViewBuilder cover: () -> Cover, @ViewBuilder supporting: () -> Supporting = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder leading: () -> Leading = { EmptyView() }) {
        self.titleStyle = AppBookType.title(title, style: titleStyle)
        self.coverWidth = coverWidth
        self.titleLineLimit = titleLineLimit
        self.highlight = highlight
        self.title = title; self.onClick = onClick; self.contentPadding = contentPadding
        self.cover = cover(); self.supporting = supporting(); self.trailing = trailing(); self.leading = leading()
    }
    public var body: some View {
        HStack(spacing: AppBookRowDefaults.coverGap) {
            leading
            cover.frame(width: coverWidth, height: coverWidth * 1.5).clipped()
            VStack(alignment: .leading, spacing: 0) {
                AppFoundText(title, query: highlight).loopText(titleStyle).lineLimit(titleLineLimit)
                supporting
            }.frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }.padding(contentPadding).frame(minHeight: AppLayout.rowHeight)
            .contentShape(RoundedRectangle(cornerRadius: AppBookRowDefaults.cornerRadius))
            .modifier(AppOptionalRowAction(onClick: onClick)).accessibilityElement(children: .contain)
    }
}
public struct AppBookRowNumber: View {
    @Environment(\.appTheme) private var theme
    let number: Int
    public init(_ number: Int) { self.number = number }
    public var body: some View {
        Text(String(number)).appTextStyle(AppBookRowDefaults.titleStyle).foregroundStyle(theme.colors[.onSurfaceVariant].color)
            .lineLimit(1).frame(width: AppBookRowDefaults.numberWidth, alignment: .trailing)
    }
}
public struct AppBookRowLine: View {
    @Environment(\.appTheme) private var theme
    let text: String; let color: Color?; let maxLines: Int; let highlight: String?
    public init(_ text: String, color: Color? = nil, maxLines: Int = 1, highlight: String? = nil) {
        self.text = text; self.color = color; self.maxLines = maxLines; self.highlight = highlight
    }
    public var body: some View { AppFoundText(text, query: highlight).appTextStyle(AppBookRowDefaults.lineStyle).foregroundStyle(color ?? theme.colors[.onSurfaceVariant].color).lineLimit(maxLines) }
}
