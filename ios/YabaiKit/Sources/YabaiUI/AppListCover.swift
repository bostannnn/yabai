import SwiftUI

public enum AppListCoverDefaults {
    public static let titleStyle = DesignTokens.Typography.bodyMedium.adjusted(weight: AppWeight.strong)
    public static let underWayTitleStyle = DesignTokens.Typography.panelTitle.adjusted(size: 24, lineHeight: 30, weight: AppWeight.strong)
    public static let gap: CGFloat = 2
    public static let mosaicCount = 4
}
public struct AppListCover<Cell: View>: View {
    @Environment(\.appTheme) private var theme
    let count: Int; let cell: (Int) -> Cell
    public init(count: Int, @ViewBuilder cell: @escaping (Int) -> Cell) { self.count = count; self.cell = cell }
    public var body: some View {
        GeometryReader { proxy in
            if count > 0 && count < AppListCoverDefaults.mosaicCount {
                cell(0).frame(width: proxy.size.width, height: proxy.size.height).clipped()
            } else {
                let width = max(0, (proxy.size.width - AppListCoverDefaults.gap) / 2)
                let height = max(0, (proxy.size.height - AppListCoverDefaults.gap) / 2)
                VStack(spacing: AppListCoverDefaults.gap) {
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: AppListCoverDefaults.gap) {
                            ForEach(0..<2, id: \.self) { column in
                                ZStack { if row * 2 + column < count { cell(row * 2 + column) } }
                                    .frame(width: width, height: height).clipped()
                            }
                        }
                    }
                }
            }
        }.aspectRatio(2 / 3, contentMode: .fit).background(theme.colors[.surfaceContainerHigh].color)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
    }
}
