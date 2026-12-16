import SwiftUI

package struct LoopReadingControl: ViewModifier {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.loopOverReadingArt) private var overArt
    package init() {}

    @ViewBuilder package func body(content: Content) -> some View {
        if opaque || colors.highContrast || contrast == .increased {
            content.background(overArt ? Color.white : colors.raised, in: Circle())
                .overlay { Circle().stroke(overArt ? LoopLight.ink : colors.onBackground, lineWidth: AppLayout.hairline)
                    .allowsHitTesting(false) }
        } else {
            #if os(iOS)
            content.glassEffect(.clear.tint(LoopLight.controlHighlight).interactive(!reduced), in: Circle())
            #else
            content.background(LoopLight.controlHighlight, in: Circle())
                .overlay { Circle().stroke(colors.hair).allowsHitTesting(false) }
            #endif
        }
    }
}

extension EnvironmentValues {
    @Entry package var loopOverReadingArt = false
}
