import SwiftUI

public enum AppCoverStackDefaults {
    public static let maxCovers = 3
    public static let width: CGFloat = 96
    public static let artWidth: CGFloat = 92
    public static let artHeight: CGFloat = 118
    public static let coverWidth: CGFloat = 64
    public static let frontTop: CGFloat = 8
    public static let frontElevation: CGFloat = 4
    public static let ring: CGFloat = 2
    public static let gap: CGFloat = 6
    public static let rowGap: CGFloat = 16
}
public struct AppCoverStack<Cover: View>: View {
    @Environment(\.appTheme) private var theme
    let name: String; let line: String?; let coverCount: Int; let selected: Bool; let onClick: () -> Void; let cover: (Int) -> Cover
    public init(_ name: String, line: String? = nil, coverCount: Int, selected: Bool, onClick: @escaping () -> Void, @ViewBuilder cover: @escaping (Int) -> Cover) {
        self.name = name; self.line = line; self.coverCount = coverCount; self.selected = selected; self.onClick = onClick; self.cover = cover
    }
    public var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: AppCoverStackDefaults.gap) {
                ZStack(alignment: .topLeading) {
                    ForEach(Array((0..<min(3, max(1, coverCount))).reversed()), id: \.self) { index in
                        cover(index).frame(width: AppCoverStackDefaults.coverWidth, height: AppCoverStackDefaults.coverWidth * 1.5)
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
                            .overlay { if index == 0 && selected { RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).strokeBorder(theme.colors[.primary].color, lineWidth: AppCoverStackDefaults.ring) } }
                            .shadow(color: AppBookType.coverShadow.opacity(index == 0 ? 0.25 : 0), radius: AppCoverStackDefaults.frontElevation)
                            .rotationEffect(.degrees(index == 2 ? 6 : index == 1 ? 2 : 0))
                            .offset(x: CGFloat(index * 10), y: CGFloat(8 - index * 4))
                    }
                }.frame(width: AppCoverStackDefaults.artWidth, height: AppCoverStackDefaults.artHeight, alignment: .topLeading)
                Text(name).appTextStyle(DesignTokens.Typography.bodySmall.adjusted(size: 13, lineHeight: 16, weight: selected ? AppWeight.strong : AppWeight.caption))
                    .foregroundStyle(theme.colors[selected ? .primary : .onSurface].color).lineLimit(2)
                if let line { Text(line).appTextStyle(DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16, weight: AppWeight.supporting)).monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color).lineLimit(1) }
            }.frame(width: AppCoverStackDefaults.width, alignment: .leading)
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
