import SwiftUI
import YabaiUI

public extension ThemeMode {
    func appTheme(systemIsDark: Bool) -> AppTheme {
        let id = designSystemID(systemIsDark: systemIsDark)
        if let themeID = AppThemeID(rawValue: id),
           let theme = DesignTokens.themes.first(where: { $0.id == themeID }) {
            return theme
        }
        // A mode can reach Settings before its palette reaches the design system.
        return resolvedIsDark(systemIsDark: systemIsDark) ? DesignTokens.graphite : DesignTokens.paper
    }

    func resolvedIsDark(systemIsDark: Bool) -> Bool {
        followsDevice ? systemIsDark : isDark
    }

    // Design-system IDs are independent of the stored preference values.
    internal func designSystemID(systemIsDark: Bool) -> String {
        switch self {
        case .system: systemIsDark ? "graphite" : "paper"
        case .paper, .light: "paper"
        case .graphite, .dark: "graphite"
        case .highContrast: "high-contrast"
        case .oledReader: "oled"
        case .sepiaReading: "sepia"
        case .terminal95: "terminal-95"
        case .crimsonCourt: "crimson-court"
        case .panelPop: "panel-pop"
        case .blueprint: "blueprint"
        case .vhsNight: "vhs-night"
        case .detectiveFile: "detective"
        }
    }
}

/// Nil for "Follow device", over a comic too: a preference overrides the whole scene, which then can't
/// tell that the phone has switched. ScreenAppearance darkens the window there instead.
internal func unifiedReaderPreferredColorScheme(for mode: ThemeMode, comicOpen: Bool = false) -> ColorScheme? {
    guard !mode.followsDevice else { return nil }
    return comicOpen || mode.resolvedIsDark(systemIsDark: false) ? .dark : .light
}

extension EnvironmentValues {
    @Entry package var systemAppearanceIsDark: Bool? = nil
}

private struct UnifiedReaderTheme: ViewModifier {
    let mode: ThemeMode
    let comicOpen: Bool
    let deviceIsDark: Bool?
    // Read the enclosing appearance before appTheme sets the content's color scheme.
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let dark = deviceIsDark ?? (colorScheme == .dark)
        let theme = mode.appTheme(systemIsDark: dark)
        ZStack {
            theme.colors.background.color.ignoresSafeArea()
            content.appTheme(theme)
                .environment(\.systemAppearanceIsDark, dark)
        }
        .preferredColorScheme(unifiedReaderPreferredColorScheme(for: mode, comicOpen: comicOpen))
    }
}

public extension View {
    func unifiedReaderTheme(_ mode: ThemeMode, comicOpen: Bool = false, deviceIsDark: Bool? = nil) -> some View {
        modifier(UnifiedReaderTheme(mode: mode, comicOpen: comicOpen, deviceIsDark: deviceIsDark))
    }
}
