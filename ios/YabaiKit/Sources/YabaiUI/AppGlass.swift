import SwiftUI

private struct AppGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.appTheme) private var theme
    let shape: S
    let container: AppColorToken
    func body(content: Content) -> some View {
        #if os(iOS)
        content.glassEffect(.regular.tint(theme.colors[container].color), in: shape)
        #else
        content.background(.regularMaterial, in: shape)
            .overlay { shape.stroke(theme.colors[.barEdge].color, lineWidth: AppLayout.hairline) }
        #endif
    }
}
public extension View {
    func appGlass<S: Shape>(in shape: S, container: AppColorToken = .surface) -> some View {
        modifier(AppGlassModifier(shape: shape, container: container))
    }
}
#Preview { KitPreview { Text("Glass").padding(AppLayout.inset).appGlass(in: Capsule()) } }
