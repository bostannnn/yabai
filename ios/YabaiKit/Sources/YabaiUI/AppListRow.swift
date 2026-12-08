import SwiftUI
import CoreModel

public enum AppListRowDefaults {
    public static let minHeight: CGFloat = 76
    public static let coverWidth = AppBookRowDefaults.coverWidth
    public static let coverGap = AppBookRowDefaults.coverGap
    public static let contentPadding = EdgeInsets(top: 8, leading: AppLayout.inset, bottom: 8, trailing: 12)
    public static let markSize: CGFloat = 18
    public static let progressHeight: CGFloat = 4
    public static let progressTop: CGFloat = 6
    public static let progressMaxWidth: CGFloat = 220
    public static let selectedSecondaryAlpha = 0.72
    public static let dividerInset = AppLayout.inset + coverWidth + coverGap
    public static let panelPadding: CGFloat = 4
    public static func segmentShape(top: Bool, bottom: Bool) -> UnevenRoundedRectangle {
        let radius = DesignTokens.Radius.radiusContainer
        return UnevenRoundedRectangle(topLeadingRadius: top ? radius : 0, bottomLeadingRadius: bottom ? radius : 0,
                                      bottomTrailingRadius: bottom ? radius : 0, topTrailingRadius: top ? radius : 0)
    }
}
/// UTF-16 windows and the shared Kotlin case mapping keep highlight offsets identical to indexOf.
func appListHighlightRanges(_ text: String, query: String?) -> [NSRange] {
    let needle = trimmed(query ?? "")
    let length = needle.utf16.count, ns = text as NSString
    guard length > 0, length <= ns.length else { return [] }
    var result: [NSRange] = [], offset = 0
    while offset + length <= ns.length {
        let range = NSRange(location: offset, length: length)
        if caseInsensitiveCompare(ns.substring(with: range), needle) == 0 { result.append(range); offset += length }
        else { offset += 1 }
    }
    return result
}
public struct AppListRow<Cover: View, Menu: View>: View {
    @Environment(\.appTheme) private var theme
    let name: String; let line: String; let onClick: () -> Void; let onLongClick: (() -> Void)?; let onLongClickLabel: String?
    let progress: Double?; let pinned: Bool; let updatesItself: Bool; let selected: Bool?; let pressed: Bool; let highlight: String?
    let cover: Cover; let menu: Menu
    public init(_ name: String, line: String, onClick: @escaping () -> Void, onLongClick: (() -> Void)? = nil,
                onLongClickLabel: String? = nil, progress: Double? = nil, pinned: Bool = false, updatesItself: Bool = false,
                selected: Bool? = nil, pressed: Bool = false, highlight: String? = nil,
                @ViewBuilder cover: () -> Cover, @ViewBuilder contextMenu: () -> Menu = { EmptyView() }) {
        self.name = name; self.line = line; self.onClick = onClick; self.onLongClick = onLongClick; self.onLongClickLabel = onLongClickLabel
        self.progress = progress; self.pinned = pinned; self.updatesItself = updatesItself; self.selected = selected; self.pressed = pressed
        self.highlight = highlight; self.cover = cover(); menu = contextMenu()
    }
    private var title: Text {
        var attributed = AttributedString(name)
        for range in appListHighlightRanges(name, query: highlight) {
            if let stringRange = Range(range, in: name),
               let start = AttributedString.Index(stringRange.lowerBound, within: attributed),
               let end = AttributedString.Index(stringRange.upperBound, within: attributed) {
                attributed[start..<end].foregroundColor = theme.colors[.primary].color
            }
        }
        return Text(attributed)
    }
    private var row: some View {
        let secondary = theme.colors[selected == true ? .onSurfaceSelected : .onSurfaceVariant].color.opacity(selected == true ? AppListRowDefaults.selectedSecondaryAlpha : 1)
        return Button(action: onClick) {
            HStack(spacing: AppListRowDefaults.coverGap) {
                if let selected { AppRoundCheck(checked: selected) }
                cover.frame(width: AppListRowDefaults.coverWidth, height: AppListRowDefaults.coverWidth * 1.5).clipped()
                VStack(alignment: .leading, spacing: 0) {
                    title.appTextStyle(AppBookRowDefaults.titleStyle).lineLimit(1)
                    AppBookRowLine(line, color: secondary)
                    if let progress { AppProgressBar(fraction: progress, height: AppListRowDefaults.progressHeight)
                        .frame(maxWidth: AppListRowDefaults.progressMaxWidth).padding(.top, AppListRowDefaults.progressTop) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if pinned { AppIcon(.Keep, size: AppListRowDefaults.markSize).foregroundStyle(secondary).accessibilityLabel("Pinned") }
                if updatesItself { AppIcon(.Tune, size: AppListRowDefaults.markSize).foregroundStyle(secondary).accessibilityLabel("Updates itself") }
                if selected == nil { AppIcon(.NavigateNext).foregroundStyle(secondary) }
            }.foregroundStyle(theme.colors[selected == true ? .onSurfaceSelected : .onSurface].color)
                .padding(AppListRowDefaults.contentPadding).frame(minHeight: AppListRowDefaults.minHeight)
                .background(theme.colors[selected == true ? .surfaceSelected : .surfaceContainerHighest].color.opacity(selected == true || pressed ? 1 : 0))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected == true ? .isSelected : [])
    }
    public var body: some View {
        Group {
            if Menu.self != EmptyView.self {
                row.contextMenu { menu }
            } else if let onLongClick {
                row.highPriorityGesture(LongPressGesture().onEnded { _ in onLongClick() })
            } else {
                row
            }
        }.accessibilityActions {
            if let onLongClick { Button(onLongClickLabel ?? "Actions", action: onLongClick) }
        }
    }
}
public struct AppListRowDivider: View {
    public init() {}
    public var body: some View { AppSettingsRowDivider(inset: AppListRowDefaults.dividerInset) }
}
