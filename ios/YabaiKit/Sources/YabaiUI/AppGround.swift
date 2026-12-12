import SwiftUI

public struct AppGround: View {
    @Environment(\.appTheme) private var theme
    public init() {}
    public var body: some View {
        let tile = GroundTileCache.image(theme.groundPattern)
        Canvas { context, size in
            if let tile {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .tiledImage(tile))
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

/// The generated patterns produce small static tiles, reused at every screen size.
/// No per-frame randomness or full-screen bitmap allocation.
@MainActor private enum GroundTileCache {
    static var images: [AppGroundPattern: Image] = [:]
    static func image(_ pattern: AppGroundPattern) -> Image? {
        if pattern == .none { return nil }
        if let image = images[pattern] { return image }
        let size: CGSize
        switch pattern {
        case .none: return nil
        case let .grid(spacing, _, _), let .dots(spacing, _, _): size = CGSize(width: spacing, height: spacing)
        case let .grain(_, tile, _): size = CGSize(width: tile, height: tile)
        // AppGround.kt: a narrow tile one band tall; the line spans its whole width.
        case let .scanlines(spacing, _, _): size = CGSize(width: spacing, height: spacing)
        }
        let renderer = ImageRenderer(content: GroundTile(pattern: pattern).frame(width: size.width, height: size.height))
        renderer.scale = 3 // Raster density, not layout geometry.
        guard let cgImage = renderer.cgImage else { return nil }
        let image = Image(decorative: cgImage, scale: renderer.scale)
        images[pattern] = image
        return image
    }
}
private struct GroundTile: View {
    let pattern: AppGroundPattern
    var body: some View {
        Canvas { context, size in
            switch pattern {
            case .none: break
            case let .grid(_, lineWidth, color):
                var path = Path()
                path.addRect(CGRect(x: 0, y: 0, width: size.width, height: lineWidth))
                path.addRect(CGRect(x: 0, y: lineWidth, width: lineWidth, height: max(0, size.height - lineWidth)))
                context.fill(path, with: .color(color.color))
            case let .grain(speckSize, tile, color):
                for speck in Self.specks {
                    let radius = min(speckSize.upperBound, max(speckSize.lowerBound, speck.2))
                    let rect = CGRect(x: speck.0 * tile - radius, y: speck.1 * tile - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(color.color))
                }
            case let .dots(_, radius, color):
                let rect = CGRect(x: size.width / 2 - radius, y: size.height / 2 - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(color.color))
            case let .scanlines(_, lineWidth, color):
                context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: lineWidth)), with: .color(color.color))
            }
        }
    }
    // AppGround.kt: deterministic positions and radii; never a per-frame random texture.
    private static let specks: [(CGFloat, CGFloat, CGFloat)] = [
        (0.07,0.12,0.6),(0.31,0.05,0.5),(0.58,0.19,0.7),(0.86,0.09,0.5),(0.18,0.38,0.7),
        (0.44,0.31,0.5),(0.71,0.44,0.6),(0.93,0.35,0.8),(0.05,0.63,0.5),(0.36,0.57,0.8),
        (0.62,0.69,0.5),(0.82,0.74,0.6),(0.14,0.86,0.7),(0.47,0.91,0.6),(0.75,0.95,0.5)
    ]
}
public extension View {
    func appGroundPattern() -> some View { background { AppGround() } }
}
#Preview { KitPreview { AppGround().frame(height: AppLayout.rowHeight) } }
