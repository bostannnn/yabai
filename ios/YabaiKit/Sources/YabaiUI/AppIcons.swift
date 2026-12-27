import SwiftUI

@MainActor private enum IconCache {
    static var images: [AppIcons: Image] = [:]
}

public struct AppIcon: View {
    public let icon: AppIcons
    public var size: CGFloat
    public init(_ icon: AppIcons, size: CGFloat = AppLayout.icon) { self.icon = icon; self.size = size }
    public var body: some View {
        LoopGlyph(icon.definition, size: size)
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
        // A decorative image takes the whole row of a context menu away from VoiceOver. The words beside it are its name.
        let image = Image(cgImage, scale: renderer.scale, label: Text(verbatim: "")).renderingMode(.template)
        IconCache.images[self] = image
        return image
    }
}
#Preview { KitPreview { HStack { AppIcon(.CollectionsBookmark); AppIcon(.Checklist); AppIcon(.Journal); AppIcon(.Settings) } } }
