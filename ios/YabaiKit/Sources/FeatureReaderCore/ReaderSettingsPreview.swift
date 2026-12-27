import SwiftUI
import YabaiUI

package extension View {
    func readerSettingsPreview(_ open: Bool, transform: (scale: CGFloat, center: CGPoint)) -> some View {
        modifier(ReaderSettingsPreview(open: open, scale: transform.scale, center: transform.center))
    }
}

private struct ReaderSettingsPreview: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let open: Bool
    let scale: CGFloat
    let center: CGPoint

    func body(content: Content) -> some View {
        content.visualEffect { layer, geometry in
            layer.scaleEffect(open ? scale : 1)
                .offset(x: open ? center.x - geometry.size.width / 2 : 0,
                        y: open ? center.y - geometry.size.height / 2 : 0)
        }
        .allowsHitTesting(!open)
        .animation(reduced ? nil : AppMotion.spatial, value: open)
        .animation(reduced || !open ? nil : AppMotion.spatial, value: scale)
        .animation(reduced || !open ? nil : AppMotion.spatial, value: center)
    }
}
