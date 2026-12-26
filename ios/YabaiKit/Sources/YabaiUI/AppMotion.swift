import SwiftUI

public enum AppMotion {
    // AppMotion.kt: mass=1, damping = 2 * dampingRatio * sqrt(stiffness).
    public static let spatial = Animation.interpolatingSpring(mass: 1, stiffness: 380, damping: 2 * 0.8 * sqrt(380))
    public static let spatialFast = Animation.interpolatingSpring(mass: 1, stiffness: 800, damping: 2 * 0.6 * sqrt(800))
    public static let effects = Animation.interpolatingSpring(mass: 1, stiffness: 1600, damping: 80)
    public static let listFold = Animation.interpolatingSpring(mass: 1, stiffness: 190, damping: 2 * sqrt(190))
    public static let coverTurn = Spring(mass: 1, stiffness: 170, damping: 2 * 0.86 * sqrt(170))
    public static let screenFadeOutMillis = 90
    public static let screenFadeInMillis = 210
    public static let fadeThroughInitialScale: CGFloat = 0.96
    public static let sharedAxisOffset: CGFloat = 30
    public static let pressedScale: CGFloat = 0.962
    public static let pressedCornerRadius: CGFloat = 14
    public static let predictiveBackShift: CGFloat = 60
    public static let predictiveBackShrink: CGFloat = 0.12
    public static let predictiveBackCornerRadius: CGFloat = 28
    public static let predictiveBackUnderneathScale: CGFloat = 0.94
}
#Preview { KitPreview { AppButton("Press and hold") {} } }
