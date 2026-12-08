import SwiftUI

extension AppRGBA {
    public var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

// Compose Color.copy(alpha:) replaces alpha, unlike Color.opacity's multiplication.
extension Color {
    func appReplacingAlpha(_ alpha: Double, in environment: EnvironmentValues) -> Color {
        var resolved = resolve(in: environment)
        resolved.opacity = Float(alpha)
        return Color(resolved)
    }
}
