import SwiftUI
import Testing
import YabaiUI
@testable import FeatureSettings

struct UnifiedReaderThemeAddedTests {
    @Test func addedEveryModeResolvesInBothAppearances() {
        for dark in [false, true] {
            for mode in ThemeMode.allCases {
                let (id, expected): (String, AppTheme) = switch mode {
                case .system: dark ? ("graphite", DesignTokens.graphite) : ("paper", DesignTokens.paper)
                case .paper, .light: ("paper", DesignTokens.paper)
                case .graphite, .dark: ("graphite", DesignTokens.graphite)
                case .highContrast: ("high-contrast", DesignTokens.highContrast)
                case .oledReader: ("oled", DesignTokens.oled)
                case .sepiaReading: ("sepia", DesignTokens.sepia)
                case .terminal95: ("terminal-95", DesignTokens.terminal95)
                case .crimsonCourt: ("crimson-court", DesignTokens.crimsonCourt)
                case .panelPop: ("panel-pop", DesignTokens.panelPop)
                case .blueprint: ("blueprint", DesignTokens.blueprint)
                case .vhsNight: ("vhs-night", DesignTokens.vhsNight)
                case .detectiveFile: ("detective", DesignTokens.detective)
                }
                // A misspelt ID can still resolve to the right palette through fallback.
                #expect(mode.designSystemID(systemIsDark: dark) == id, "\(mode)")
                #expect(mode.appTheme(systemIsDark: dark) == expected, "\(mode), system dark \(dark)")
            }
        }
    }

    @Test func addedEveryModeHasItsOwnPaletteAndNoneFallsBack() {
        // Since the design system has all eleven themes (2026-12-12), the Graphite/Paper fallback is unreachable.
        for mode in ThemeMode.allCases {
            for dark in [false, true] {
                #expect(AppThemeID(rawValue: mode.designSystemID(systemIsDark: dark)) != nil, "\(mode)")
            }
        }
    }

    @Test func addedResolvedDarknessMatchesEveryPaletteInBothAppearances() {
        for mode in ThemeMode.allCases {
            for dark in [false, true] {
                let palette = mode.appTheme(systemIsDark: dark)
                #expect(mode.resolvedIsDark(systemIsDark: dark) == palette.isDark, "\(mode), system dark \(dark)")
            }
        }
    }

    @Test func addedPreferredColorSchemeForEveryMode() {
        for mode in ThemeMode.allCases {
            let expected: ColorScheme? = mode == .system ? nil : (mode.isDark ? .dark : .light)
            #expect(unifiedReaderPreferredColorScheme(for: mode, comicOpen: true) == (mode == .system ? nil : .dark), "\(mode)")
            #expect(unifiedReaderPreferredColorScheme(for: mode, comicOpen: false) == expected, "\(mode)")
        }
    }

    @MainActor @Test func addedRootRendersWindowGroundAndOverridesOnlyTheContentAppearance() throws {
        let cases: [(ThemeMode, ColorScheme, AppTheme)] = [
            (.system, .light, DesignTokens.paper), (.system, .dark, DesignTokens.graphite),
            (.blueprint, .light, DesignTokens.blueprint), (.detectiveFile, .dark, DesignTokens.detective)
        ]
        for (mode, appearance, expected) in cases {
            let root = ThemeProbe().unifiedReaderTheme(mode).environment(\.colorScheme, appearance)
            let reference = HStack(spacing: 0) {
                expected.colors.background.color
                expected.colors.primary.color
            }
            let actual = try pixels(root)
            let wanted = try pixels(reference)
            #expect(actual == wanted, "\(mode) in \(appearance)")
        }
    }

    private struct ThemeProbe: View {
        @Environment(\.appTheme) private var theme
        @Environment(\.colorScheme) private var appearance

        var body: some View {
            HStack(spacing: 0) {
                Color.clear
                theme.isDark == (appearance == .dark) ? theme.colors.primary.color : Color.clear
            }
        }
    }

    @MainActor private func pixels(_ view: some View) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: 2, height: 1))
        let image = try #require(renderer.cgImage)
        let bytes = try #require(image.dataProvider?.data)
        // Compare only the two pixels, excluding any row padding.
        return (bytes as Data).prefix(2 * image.bitsPerPixel / 8)
    }
}
