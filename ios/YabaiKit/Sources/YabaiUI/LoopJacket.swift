import SwiftUI

extension EnvironmentValues {
    @Entry var jacketPressed = false
    @Entry var detailJacket = false
    @Entry package var featuredJacket = false
}

enum LoopJacketDepth {
    // Limit travel to the space beneath the jacket, including during rubber-banding.
    static func drift(top: CGFloat, reduced: Bool) -> CGFloat {
        reduced ? 0 : min(12, max(-5, -top * 0.105))
    }

    static func lift(featured: Bool, pressed: Bool) -> CGFloat {
        pressed ? 1 : (featured ? 10 : 4)
    }
}

/// Shadow the silhouette instead of rasterizing the image, progress and badges.
package struct LoopJacket: ViewModifier {
    @Environment(\.featuredJacket) private var featured
    @Environment(\.detailJacket) private var detail
    @Environment(\.jacketPressed) private var pressed
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    let shape: AppCoverShape
    package init(comic: Bool) { shape = AppCoverShape(comic: comic) }

    package func body(content: Content) -> some View {
        let strong = colors.highContrast || contrast == .increased
        let lift = LoopJacketDepth.lift(featured: featured, pressed: pressed)
        let light = AppBookType.coverHighlight
        let shade = AppBookType.coverShadow
        content.clipShape(shape)
            .overlay {
                if strong {
                    shape.stroke(colors.onBackground, lineWidth: AppLayout.hairline)
                } else {
                    shape.stroke(LinearGradient(
                        colors: [light.opacity(pressed ? 0.2 : 0.46), light.opacity(0.13),
                                 shade.opacity(0.23), light.opacity(0.16)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ), lineWidth: AppLayout.hairline)
                }
            }
            .background {
                if detail && !strong {
                    shape.fill(Color.black).shadow(color: .black.opacity(4.0 / 15), radius: 12, y: 10)
                } else if !strong {
                    shape.fill(shade)
                        .shadow(color: shade.opacity(0.32), radius: min(2, lift), y: min(2, lift))
                        .shadow(color: shade.opacity(featured ? 0.31 : 0.23),
                                radius: lift * 1.15, x: lift * 0.32, y: lift)
                }
            }
    }
}

/// The title stays in the scroll plane. Only the raised jacket follows a little later.
package struct LoopReadingJacket: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.loopReadingPane) private var pane
    @Environment(\.jacketPressed) private var pressed
    package init() {}
    package func body(content: Content) -> some View {
        let still = reduced || pane
        content.environment(\.featuredJacket, true)
            .scaleEffect(pressed ? 0.975 : 1)
            .visualEffect { view, proxy in
                view.offset(y: LoopJacketDepth.drift(top: proxy.frame(in: .scrollView(axis: .vertical)).minY,
                                                    reduced: still))
            }
    }
}

struct JacketPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled
    let reading: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && !reduced
        configuration.label
            .environment(\.jacketPressed, down)
            .scaleEffect(down && !reading ? 0.975 : 1)
            .opacity(enabled ? (configuration.isPressed && reduced ? 0.72 : 1) : AppLayout.disabledAlpha)
            .animation(reduced ? nil : (down ? AppMotion.effects : AppMotion.spatial), value: down)
    }
}
