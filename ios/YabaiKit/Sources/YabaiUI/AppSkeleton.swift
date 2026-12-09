import SwiftUI

public enum AppSkeletonDefaults {
    public static let periodMillis: Int64 = 1400
    public static let minAlpha: Float = 0.45
}
public func skeletonPulseAlpha(_ timeMillis: Int64) -> Float {
    let phase = Float(timeMillis % AppSkeletonDefaults.periodMillis) / Float(AppSkeletonDefaults.periodMillis)
    let t = phase < 0.5 ? phase * 2 : (1 - phase) * 2
    // Compose FastOutSlowInEasing = cubic-bezier(0.4, 0, 0.2, 1).
    var low: Float = 0, high: Float = 1
    for _ in 0..<24 {
        let u = (low + high) / 2
        let x = 3 * (1-u) * (1-u) * u * 0.4 + 3 * (1-u) * u * u * 0.2 + u*u*u
        if x < t { low = u } else { high = u }
    }
    let u = (low + high) / 2
    let eased = 3 * (1-u) * u*u + u*u*u
    return 1 - (1 - AppSkeletonDefaults.minAlpha) * eased
}
private struct AppSkeletonPulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        TimelineView(.animation(paused: reduceMotion)) { clock in
            content.opacity(reduceMotion ? 1 : Double(skeletonPulseAlpha(Int64(clock.date.timeIntervalSince1970 * 1000))))
        }
    }
}
public extension View { func appSkeletonPulse() -> some View { modifier(AppSkeletonPulse()) } }
#Preview { KitPreview { AppPanel { Text("Loading").padding(AppLayout.inset) }.appSkeletonPulse() } }
