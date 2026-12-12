import Foundation
import Testing
import YabaiUI
@testable import FeatureSettings

struct ThemeCharacterTest {
    private let minChroma = 0.04
    private let minDistance = 0.045

    // Compare each palette once. Missing IDs join both sets when their tokens arrive.
    private static func hasPalette(_ mode: ThemeMode) -> Bool {
        AppThemeID(rawValue: mode.designSystemID(systemIsDark: mode.isDark)) != nil
    }

    private let pickable = ThemeMode.settingsEntries.filter { $0 != .system && hasPalette($0) }
    private let character = [
        ThemeMode.terminal95, .crimsonCourt, .vhsNight, .blueprint, .detectiveFile
    ].filter(hasPalette)

    private func scheme(_ mode: ThemeMode) -> AppTheme {
        mode.appTheme(systemIsDark: mode.isDark)
    }

    @Test func `exactly the five character themes have a character`() {
        for mode in pickable {
            // Kotlin compares the whole character with UnifiedReaderQuietCharacter; a quiet theme's
            // generated character is on-surface for the label and outline-variant at 28% for the edge.
            let theme = scheme(mode)
            let quiet = theme.character.groundPattern == .none && !theme.character.accentSelection
                && theme.character.labelColor == theme.colors.onSurface
                && theme.character.barEdgeColor == theme.colors.outlineVariant.replacingAlpha(0.28)
            let isCharacter = !quiet
            #expect(isCharacter == character.contains(mode), "\(mode)")
        }
    }

    @Test func `a character theme's ground is coloured`() {
        for mode in character {
            let (_, a, b) = oklab(scheme(mode).colors.background)
            let chroma = hypot(a, b)
            #expect(chroma >= minChroma, "\(mode) ground chroma")
        }
    }

    @Test func `a character theme's ground stands apart from every other theme's`() {
        for mode in character {
            for other in pickable where other != mode {
                let separation = distance(scheme(mode).colors.background, scheme(other).colors.background)
                #expect(separation >= minDistance, "\(mode) from \(other)")
            }
        }
    }

    @Test func `a character theme's label accent reads on its ground and its panels`() {
        for mode in character {
            let theme = scheme(mode)
            let label = theme.character.labelColor
            // AppRGBA has no Unspecified sentinel. A character label must be visible.
            #expect(label.alpha > 0, "\(mode) label")
            for ground in [theme.colors.background, theme.colors.surfaceContainer] {
                #expect(contrast(label, ground) >= 4.5, "\(mode) label on \(ground)")
            }
        }
    }

    @Test func `the reading card stands apart from the ground in every theme and its text reads on it`() {
        for mode in pickable {
            let colors = scheme(mode).colors
            let card = cardStepColor(ground: colors.background, ink: colors.onBackground,
                                     faintText: colors.onSurfaceVariant)
            #expect(contrast(colors.background, card) >= Double(CardStepContrast), "\(mode) card")
            for text in [colors.onSurface, colors.onSurfaceVariant] {
                #expect(contrast(text, card) >= 4.5, "\(mode) text on the card")
            }
        }
    }

    // Kotlin's own check: Compose luminance() from Float channels, widened to Double before the ratio.
    private func contrast(_ first: AppRGBA, _ second: AppRGBA) -> Double {
        func luminance(_ color: AppRGBA) -> Double {
            func linear(_ channel: Double) -> Double {
                let c = Double(Float(channel))
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return Double(Float(0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)))
        }
        let la = luminance(first), lb = luminance(second)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private func distance(_ first: AppRGBA, _ second: AppRGBA) -> Double {
        let (l1, a1, b1) = oklab(first)
        let (l2, a2, b2) = oklab(second)
        return sqrt(pow(l1 - l2, 2) + pow(a1 - a2, 2) + pow(b1 - b2, 2))
    }

    private func oklab(_ color: AppRGBA) -> (Double, Double, Double) {
        func linear(_ channel: Double) -> Double {
            let c = Double(Float(channel))
            return c <= Double(Float(0.04045)) ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r = linear(color.red), g = linear(color.green), b = linear(color.blue)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return (
            0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        )
    }
}
