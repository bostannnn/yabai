import SwiftUI

public enum AppBookType {
    // Cover art's shading does not follow the theme (AppBookType.kt black/white stops).
    public static let coverShadow = Color.black
    static let coverHighlight = Color.white
    public static func title(_ text: String, style: AppTextStyle) -> AppTextStyle {
        // Use one face for the whole title. Crimson Pro has no Cyrillic glyphs.
        let system = text.unicodeScalars.contains { (0x0400...0x052F).contains($0.value) }
        return AppTextStyle(size: style.size, lineHeight: style.lineHeight, weight: LoopType.title.weight,
                            letterSpacingEm: style.family == .book ? style.letterSpacingEm : nil,
                            family: .book, group: system ? "System" : LoopType.title.group)
    }
    public static func title(_ style: AppTextStyle, comic: Bool = false) -> AppTextStyle {
        title("", style: style)
    }
}
public struct ComicPileStep: Equatable, Hashable, Sendable {
    public let aside, down: CGFloat
    public static let close = Self(aside: AppLayout.coverPileStep, down: AppLayout.coverPileStep)
    public static let wide = Self(aside: 7, down: 10)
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
    let comic: Bool
    @Environment(\.jacketPressed) private var pressed
    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            GeometryReader { proxy in
                LinearGradient(stops: [
                    .init(color: AppBookType.coverShadow.opacity(0.34), location: 0),
                    .init(color: AppBookType.coverHighlight.opacity(pressed ? 0.1 : 0.2), location: 0.23),
                    .init(color: AppBookType.coverHighlight.opacity(0.04), location: 0.47),
                    .init(color: AppBookType.coverShadow.opacity(0.21), location: 0.60),
                    .init(color: AppBookType.coverHighlight.opacity(0.08), location: 0.70),
                    .init(color: AppBookType.coverHighlight.opacity(0), location: 1)
                ], startPoint: .leading, endPoint: .trailing)
                .frame(width: min(14, proxy.size.width * AppLayout.coverSpineReach) * (comic ? 0.62 : 1))
            }.allowsHitTesting(false)
        }
    }
}
private struct ComicPile: ViewModifier {
    @Environment(\.appTheme) private var theme
    let gap: AppColorToken
    let step: ComicPileStep
    let issues: [Image?]
    let towardStart: Bool
    func body(content: Content) -> some View {
        ZStack {
            ForEach([2, 1], id: \.self) { layer in
                let issue = issues.indices.contains(layer - 1) ? issues[layer - 1] : nil
                let shade = issue == nil ? (layer == 2 ? 0.55 : 0.35) : (layer == 2 ? 0.40 : 0.20)
                content.overlay {
                    if let issue {
                        GeometryReader { proxy in
                            issue.resizable().scaledToFill()
                                .frame(width: proxy.size.width, height: proxy.size.height)
                                .clipShape(AppCoverShape(comic: true))
                        }.accessibilityHidden(true).allowsHitTesting(false)
                    }
                }
                    .overlay { AppCoverShape(comic: true).fill(AppBookType.coverShadow.opacity(shade)) }
                    .overlay { AppCoverShape(comic: true).stroke(theme.colors[gap].color, lineWidth: AppLayout.hairline) }
                    // SwiftUI turns the offset round from right to left itself.
                    .offset(x: CGFloat(layer) * step.aside * (towardStart ? -1 : 1), y: CGFloat(layer) * step.down)
            }
            content
        }
    }
}
public extension View {
    func coverSpine(comic: Bool = false) -> some View { modifier(CoverSpine(comic: comic)) }
    func comicPile(gap: AppColorToken = .background, step: ComicPileStep = .close, issues: [Image?] = [],
                   towardStart: Bool = false) -> some View {
        modifier(ComicPile(gap: gap, step: step, issues: issues, towardStart: towardStart))
    }
}
#Preview { KitPreview { Text("The Lantern Keepers").appTextStyle(AppBookType.title(AppTypography.displayTitle)); Text("Neon Ronin").appTextStyle(AppBookType.title(AppTypography.displayTitle, comic: true)) } }
