import SwiftUI
import CoreModel

public struct AppTile: Equatable, Hashable, Sendable {
    public let key: String; public let label: String; public let supporting: String?; public let selected: Bool
    public init(key: String, label: String, supporting: String? = nil, selected: Bool = false) { self.key = key; self.label = label; self.supporting = supporting; self.selected = selected }
    public static func == (a: Self, b: Self) -> Bool { textEquals(a.key, b.key) && textEquals(a.label, b.label) && a.supporting.map(textKey) == b.supporting.map(textKey) && a.selected == b.selected }
    public func hash(into hasher: inout Hasher) { hasher.combine(textKey(key)); hasher.combine(textKey(label)); hasher.combine(supporting.map(textKey)); hasher.combine(selected) }
}
public enum AppTileGridDefaults {
    public static let minHeight: CGFloat = 56
    public static let gap: CGFloat = 8
    public static let horizontalPadding: CGFloat = 12
    public static let verticalPadding: CGFloat = 8
    public static let lineGap: CGFloat = 2
    public static let maxTiles = 6
    public static let maxThirdLabel = 11
    public static func columnsFor(count: Int, longestLabel: Int = 0) -> Int { count == 2 || count == 4 || longestLabel > maxThirdLabel ? 2 : 3 }
}
public struct AppTileGrid: View {
    @Environment(\.appTheme) private var theme
    let tiles: [AppTile]; let onTileClick: (AppTile) -> Void; let more: AppTile?; let onMoreClick: (() -> Void)?
    public init(tiles: [AppTile], onTileClick: @escaping (AppTile) -> Void, more: AppTile? = nil, onMoreClick: (() -> Void)? = nil) {
        self.tiles = tiles; self.onTileClick = onTileClick; self.more = more; self.onMoreClick = onMoreClick
    }
    public var body: some View {
        let cells = tiles + (more.map { [$0] } ?? [])
        let columns = AppTileGridDefaults.columnsFor(count: cells.count, longestLabel: tiles.map { $0.label.utf16.count }.max() ?? 0)
        Grid(horizontalSpacing: AppTileGridDefaults.gap, verticalSpacing: AppTileGridDefaults.gap) {
            ForEach(0..<(cells.count + columns - 1) / columns, id: \.self) { row in
                GridRow {
                    ForEach(0..<columns, id: \.self) { col in
                        let index = row * columns + col
                        if index < cells.count { tile(cells[index], isMore: index >= tiles.count) }
                        else { Color.clear.gridCellUnsizedAxes(.vertical) }
                    }
                }
            }
        }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
    }
    private func tile(_ tile: AppTile, isMore: Bool) -> some View {
        let selected = tile.selected && !isMore
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
        return Button { if isMore { onMoreClick?() } else { onTileClick(tile) } } label: {
            VStack(alignment: .leading, spacing: AppTileGridDefaults.lineGap) {
                Text(tile.label).appTextStyle(DesignTokens.Typography.bodyMedium.adjusted(size: 14, lineHeight: 18, weight: 500))
                    .foregroundStyle(theme.colors[selected ? .onPrimaryContainer : isMore ? .primary : .onSurface].color).lineLimit(2)
                if let line = tile.supporting { Text(line).appTextStyle(DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16, weight: 400)).monospacedDigit()
                    .foregroundStyle(theme.colors[selected ? .onPrimaryContainer : .onSurfaceVariant].color).lineLimit(1) }
            }.padding(.horizontal, AppTileGridDefaults.horizontalPadding).padding(.vertical, AppTileGridDefaults.verticalPadding)
                .frame(maxWidth: .infinity, minHeight: AppTileGridDefaults.minHeight, maxHeight: .infinity, alignment: .leading)
                .background(theme.colors[selected ? .primaryContainer : .surfaceContainer].color.opacity(isMore ? 0 : 1), in: shape)
                .overlay { if selected || isMore { shape.strokeBorder(theme.colors[selected ? .primary : .outlineVariant].color, lineWidth: AppLayout.hairline) } }
        }.buttonStyle(AppPress()).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
