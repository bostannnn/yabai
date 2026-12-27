import SwiftUI

/// The engraved face is smaller than the iPhone's 48pt target. Adjacent targets
/// therefore meet at their edges, leaving seven visible points between discs.
package struct LoopReadingControl: ViewModifier {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.loopOverReadingArt) private var overArt
    let size: CGFloat
    let active: Bool

    package func body(content: Content) -> some View {
        let strong = colors.highContrast || contrast == .increased
        let face = active ? colors.action : overArt ? colors.background : colors.surfaceContainer
        content.modifier(AppForegroundColor(color: active ? colors.onAction : nil))
            .background {
                Circle().fill(
                    !active && overArt && !strong && !opaque
                    ? AnyShapeStyle(LinearGradient(colors: [.white.opacity(0.29), .white.opacity(0.13)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
                    : AnyShapeStyle(face))
                    .overlay {
                        if strong || (opaque && overArt) {
                            Circle().strokeBorder(overArt ? colors.coverInk : colors.onBackground, lineWidth: 1)
                        } else if !active && overArt && !opaque {
                            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.08)],
                                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
                        }
                    }
                    .frame(width: size, height: size)
                    .allowsHitTesting(false)
            }
    }
}

extension EnvironmentValues {
    @Entry package var loopOverReadingArt = false
    @Entry var loopMastButton = false
}

struct LoopControlGlyph: View {
    let icon: AppIcons
    let size: CGFloat
    @Environment(\.loopMastButton) private var mast
    var body: some View {
        if mast && (icon == .Search || icon == .Download) {
            LoopGlyph(icon == .Download ? "download" : "search", size: icon == .Download ? 20 : 23, stroke: 1.85)
        } else {
            AppIcon(icon, size: mast ? 23 : size)
        }
    }
}
