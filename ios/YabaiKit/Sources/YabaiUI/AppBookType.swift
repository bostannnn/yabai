import SwiftUI

public enum AppBookType {
    // Cover art's shading does not follow the theme (AppBookType.kt black/white stops).
    public static let coverShadow = Color.black
    static let coverHighlight = Color.white
    public static func title(_ style: AppTextStyle) -> AppTextStyle {
        style.adjusted(weight: style.weight == 400 ? 400 : 500, family: .book)
    }
    public static func title(_ style: AppTextStyle, comic: Bool) -> AppTextStyle {
        comic ? style.adjusted(weight: 500) : title(style)
    }
}
public struct AppCoverShape: Shape {
    public var comic: Bool
    public init(comic: Bool = false) { self.comic = comic }
    public func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: AppLayout.coverSpineCorner,
                               bottomLeadingRadius: AppLayout.coverSpineCorner,
                               bottomTrailingRadius: comic ? AppLayout.coverSpineCorner : AppLayout.coverEdgeCorner,
                               topTrailingRadius: comic ? AppLayout.coverSpineCorner : AppLayout.coverEdgeCorner).path(in: rect)
    }
    public static let pileDepth = AppLayout.coverPileStep * 2
}
private struct CoverSpine: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            GeometryReader { proxy in
                LinearGradient(stops: [
                    .init(color: AppBookType.coverShadow.opacity(0.22), location: 0),
                    .init(color: AppBookType.coverHighlight.opacity(0.08), location: 0.28),
                    .init(color: AppBookType.coverShadow.opacity(0.06), location: 0.67),
                    .init(color: AppBookType.coverShadow.opacity(0), location: 1)
                ], startPoint: .leading, endPoint: .trailing).frame(width: proxy.size.width * AppLayout.coverSpineReach)
            }.allowsHitTesting(false)
        }
    }
}
private struct ComicPile: ViewModifier {
    @Environment(\.appTheme) private var theme
    @Environment(\.layoutDirection) private var direction
    let gap: AppColorToken
    func body(content: Content) -> some View {
        ZStack {
            ForEach([2, 1], id: \.self) { layer in
                content.overlay { AppCoverShape(comic: true).fill(AppBookType.coverShadow.opacity(layer == 2 ? 0.55 : 0.35)) }
                    .overlay { AppCoverShape(comic: true).stroke(theme.colors[gap].color, lineWidth: AppLayout.hairline) }
                    .offset(x: CGFloat(layer) * AppLayout.coverPileStep * (direction == .rightToLeft ? -1 : 1), y: CGFloat(layer) * AppLayout.coverPileStep)
            }
            content
        }
    }
}
public extension View {
    func coverSpine() -> some View { modifier(CoverSpine()) }
    func comicPile(gap: AppColorToken = .background) -> some View { modifier(ComicPile(gap: gap)) }
}
#Preview { KitPreview { Text("The Lantern Keepers").appTextStyle(AppBookType.title(AppTypography.displayTitle)); Text("Neon Ronin").appTextStyle(AppBookType.title(AppTypography.displayTitle, comic: true)) } }
