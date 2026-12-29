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
    public static let dividerInset = AppLayout.inset + coverWidth + coverGap
    public static let panelPadding: CGFloat = 4
    public static func segmentShape(top: Bool, bottom: Bool) -> UnevenRoundedRectangle {
        let radius = DesignTokens.Radius.radiusContainer
        return UnevenRoundedRectangle(topLeadingRadius: top ? radius : 0, bottomLeadingRadius: bottom ? radius : 0,
                                      bottomTrailingRadius: bottom ? radius : 0, topTrailingRadius: top ? radius : 0)
    }
}
/// The letters a search found, matched as the search matches them. Ranges are whole characters, accents included.
func appListHighlightRanges(_ text: String, query: String?) -> [NSRange] {
    let needle = normalizedSearchText(query ?? "")
    guard !needle.isEmpty else { return [] }
    let folded = AppFoldedText(text)
    let whole = folded.ranges(of: needle)
    guard whole.isEmpty else { return whole }
    // Words are found in any order, so each is marked where it stands.
    let words = needle.split(whereSeparator: \.isWhitespace).map(String.init)
    guard words.count > 1 else { return [] }
    return words.flatMap { folded.ranges(of: $0) }
}
/// A text as search reads it. Each of its units knows the character it came from.
private struct AppFoldedText {
    private let value: NSString
    private let characters: [NSRange]
    init(_ text: String) {
        var value = "", characters: [NSRange] = [], offset = 0
        for character in text {
            let part = searchFold(String(character)), length = character.utf16.count
            value += part
            characters += Array(repeating: NSRange(location: offset, length: length), count: part.utf16.count)
            offset += length
        }
        self.value = value as NSString
        self.characters = characters
    }
    func ranges(of needle: String) -> [NSRange] {
        var result: [NSRange] = [], start = 0
        while start < value.length {
            let found = value.range(of: needle, options: .literal, range: NSRange(location: start, length: value.length - start))
            guard found.location != NSNotFound, found.length > 0 else { break }
            result.append(NSUnionRange(characters[found.location], characters[NSMaxRange(found) - 1]))
            start = NSMaxRange(found)
        }
        return result
    }
}
/// A name with the letters a search was after in the action colour.
public struct AppFoundText: View {
    @Environment(\.loopColors) private var loop
    let name: String
    let query: String?
    public init(_ name: String, query: String?) { self.name = name; self.query = query }
    public var body: some View { query == nil ? Text(name) : marked }
    private var marked: Text {
        var attributed = AttributedString(name)
        for range in appListHighlightRanges(name, query: query) {
            if let stringRange = Range(range, in: name),
               let start = AttributedString.Index(stringRange.lowerBound, within: attributed),
               let end = AttributedString.Index(stringRange.upperBound, within: attributed) {
                attributed[start..<end].foregroundColor = loop.action
            }
        }
        return Text(attributed)
    }
}
public struct AppListRow<Cover: View, Menu: View>: View {
    @Environment(\.loopColors) private var loop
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
    private var title: some View { AppFoundText(name, query: highlight) }
    private var row: some View {
        let secondary = selected == true ? loop.mutedOnWash : loop.muted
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
                if selected == nil { AppIcon(.NavigateNext, size: AppSettingsDefaults.chevronSize).foregroundStyle(secondary) }
            }.foregroundStyle(selected == true ? loop.onWash : loop.onBackground)
                .padding(AppListRowDefaults.contentPadding).frame(minHeight: AppListRowDefaults.minHeight)
                .background(selected == true ? loop.wash : pressed ? loop.soft : Color.clear)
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
