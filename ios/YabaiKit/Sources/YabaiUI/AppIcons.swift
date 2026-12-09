import SwiftUI

@MainActor private enum IconCache {
    // Bounded by the generated icon inventory. A failed parse is cached as an empty result.
    static var paths: [AppIcons: [Path]] = [:]
    static var images: [AppIcons: Image] = [:]
    static func parsed(_ icon: AppIcons) -> [Path] {
        if let result = paths[icon] { return result }
        let result = icon.definition.parts.map { part in
            ((try? SVGPathParser.parse(part.data)) ?? Path())
                .applying(CGAffineTransform(translationX: part.translateX, y: part.translateY))
        }
        paths[icon] = result
        return result
    }
}

public struct AppIcon: View {
    public let icon: AppIcons
    public var size: CGFloat
    public init(_ icon: AppIcons, size: CGFloat = AppLayout.icon) { self.icon = icon; self.size = size }
    public var body: some View {
        let definition = icon.definition
        let paths = IconCache.parsed(icon)
        ZStack {
            ForEach(Array(zip(paths, definition.parts).enumerated()), id: \.offset) { _, pair in
                pair.0.applying(CGAffineTransform(scaleX: size / definition.width, y: size / definition.height))
                    .fill(.foreground, style: FillStyle(eoFill: pair.1.evenOdd))
            }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}
public extension AppIcons {
    /// Template image for native tab and menu labels. SwiftUI owns tint in those places.
    @MainActor func templateImage() -> Image {
        if let cached = IconCache.images[self] { return cached }
        let renderer = ImageRenderer(content: AppIcon(self).foregroundStyle(DesignTokens.graphite.colors[.onSurface].color))
        // Preserve sharp curves on Retina displays. This is raster density, not layout geometry.
        renderer.scale = 3
        guard let cgImage = renderer.cgImage else { return Image(decorative: "", bundle: .module) }
        let image = Image(decorative: cgImage, scale: renderer.scale).renderingMode(.template)
        IconCache.images[self] = image
        return image
    }
}
#Preview { KitPreview { HStack { AppIcon(.CollectionsBookmark); AppIcon(.Checklist); AppIcon(.History); AppIcon(.Settings) } } }
