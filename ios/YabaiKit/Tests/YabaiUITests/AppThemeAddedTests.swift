import Foundation
import Testing
import YabaiUI

struct AppThemeAddedTests {
    private func rgb(_ hex: UInt32, alpha: Double = 1) -> AppRGBA {
        AppRGBA(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
                blue: Double(hex & 255) / 255, alpha: alpha)
    }

    @Test func addedPaperSemanticColors() {
        let colors = DesignTokens.paper.semanticColors
        #expect(!colors.isDark)
        #expect(colors.appBackground == rgb(0xFFF8F0))
        #expect(colors.surfaceBase == rgb(0xFFFBF7))
        #expect(colors.surfaceRaised == rgb(0xF7EBDE))
        #expect(colors.surfaceCard == rgb(0xEAE4DD))
        #expect(colors.surfaceOverlay == rgb(0xF0E3D6))
        #expect(colors.surfaceSelected == rgb(0xD3E7EF))
        #expect(colors.onSurfaceSelected == rgb(0x09232D))
        #expect(colors.readerChrome == rgb(0x1B1C1F, alpha: 0.88))
        #expect(colors.readerChromeElevated == rgb(0xE8DCCF, alpha: 0.94))
        #expect(colors.readerScrim == rgb(0x1B1C1F, alpha: 0.46))
        #expect(colors.readerCanvas == rgb(0x1B1C1F))
        #expect(colors.readerAccent == rgb(0x405F6B))
        #expect(colors.onReaderAccent == rgb(0xFFFFFF))
        #expect(colors.readerAccentContainer == rgb(0xD3E7EF))
        #expect(colors.onReaderAccentContainer == rgb(0x09232D))
    }

    @Test func addedGraphiteSemanticColors() {
        let colors = DesignTokens.graphite.semanticColors
        #expect(colors.isDark)
        #expect(colors.appBackground == rgb(0x101214))
        #expect(colors.surfaceBase == rgb(0x171A1D))
        #expect(colors.surfaceRaised == rgb(0x252A2F))
        #expect(colors.surfaceCard == rgb(0x222427))
        #expect(colors.surfaceOverlay == rgb(0x30363C))
        #expect(colors.surfaceSelected == rgb(0x393646))
        #expect(colors.onSurfaceSelected == rgb(0xE9E1FF))
        #expect(colors.readerChrome == rgb(0x000000, alpha: 0.94))
        #expect(colors.readerChromeElevated == rgb(0x3C434A, alpha: 0.98))
        #expect(colors.readerScrim == rgb(0x000000, alpha: 0.74))
        #expect(colors.readerCanvas == rgb(0x0B0D0F))
        #expect(colors.readerAccent == rgb(0xC9B6FF))
        #expect(colors.onReaderAccent == rgb(0x211636))
        #expect(colors.readerAccentContainer == rgb(0x393646))
        #expect(colors.onReaderAccentContainer == rgb(0xE9E1FF))
    }

    @Test func addedEverySurfaceAliasMatchesKotlin() {
        for theme in DesignTokens.themes {
            let colors = theme.colors
            let roles = theme.semanticColors
            #expect(roles.isDark == theme.isDark, "\(theme.name)")
            #expect(roles.appBackground == colors.background, "\(theme.name)")
            #expect(roles.surfaceBase == colors.surface, "\(theme.name)")
            #expect(roles.surfaceRaised == colors.surfaceContainer, "\(theme.name)")
            let card = cardStepColor(ground: colors.background, ink: colors.onBackground,
                                     faintText: colors.onSurfaceVariant)
            #expect(roles.surfaceCard == colors.surfaceCard, "\(theme.name)")
            // Pin both sides so a known colour difference cannot mask a new regression.
            let difference: (token: UInt32, calculated: UInt32)? = switch theme.id {
            case .paper: (0xEAE4DD, 0xE9E3DC)
            case .highContrast: (0x1A1A1A, 0x1B1B1B)
            case .oled: (0x191A1B, 0x1A1B1C)
            case .sepia: (0xE3D7C5, 0xE2D7C5)
            case .terminal95: (0x132D1D, 0x142E1D)
            case .crimsonCourt: (0x3A1D29, 0x3B1E2A)
            default: nil
            }
            if let difference {
                #expect(roles.surfaceCard == rgb(difference.token), "\(theme.name)")
                #expect(card == rgb(difference.calculated), "\(theme.name)")
                withKnownIssue("\(theme.name) surface-card differs from cardStepColor") {
                    #expect(roles.surfaceCard == card)
                }
            } else {
                #expect(roles.surfaceCard == card, "\(theme.name) surfaceCard")
            }
            #expect(roles.surfaceOverlay == colors.surfaceContainerHigh, "\(theme.name)")
            #expect(roles.surfaceSelected == colors.primaryContainer, "\(theme.name)")
            #expect(roles.onSurfaceSelected == colors.onPrimaryContainer, "\(theme.name)")
        }
    }

    @Test func addedBlueprintCharacterMatchesKotlin() {
        let character = DesignTokens.blueprint.character
        #expect(character.accentSelection)
        #expect(character.labelColor == rgb(0x9BE7FF))
        #expect(character.barEdgeColor == rgb(0x9BE7FF, alpha: 0.35))
        withKnownIssue("Blueprint bar-edge alpha is 0.35 in tokens and 89/255 in Kotlin") {
            #expect(character.barEdgeColor.alpha == 89.0 / 255)
        }
        guard case let .grid(_, _, color) = character.groundPattern else {
            Issue.record("Blueprint must have a grid")
            return
        }
        #expect(color == rgb(0x9BE7FF, alpha: 0.08))
        withKnownIssue("Blueprint ground-pattern alpha is 0.08 in tokens and 20/255 in Kotlin") {
            #expect(color.alpha == 20.0 / 255)
        }
    }

    /// UnifiedReaderTheme.kt's three late character themes: the tokens' percentages round to Kotlin's alpha bytes.
    @Test func addedLateCharacterThemesMatchKotlin() {
        func byte(_ alpha: Double) -> Int { Int((alpha * 255).rounded()) }
        let terminal = DesignTokens.terminal95.character
        #expect(terminal.accentSelection)
        #expect(terminal.labelColor == rgb(0x7CFF8A))
        #expect(terminal.barEdgeColor.replacingAlpha(1) == rgb(0x7CFF8A) && byte(terminal.barEdgeColor.alpha) == 0x73)
        guard case let .dots(spacing, radius, dot) = terminal.groundPattern else {
            Issue.record("Terminal 95 must have a dot grid")
            return
        }
        #expect(spacing == 16 && radius == 1)
        #expect(dot.replacingAlpha(1) == rgb(0x7CFF8A) && byte(dot.alpha) == 0x1C)

        let crimson = DesignTokens.crimsonCourt.character
        #expect(crimson.accentSelection)
        #expect(crimson.groundPattern == .none)
        #expect(crimson.labelColor == rgb(0xE8C276))
        #expect(crimson.barEdgeColor.replacingAlpha(1) == rgb(0xE8C276) && byte(crimson.barEdgeColor.alpha) == 0x73)

        let vhs = DesignTokens.vhsNight.character
        #expect(vhs.accentSelection)
        #expect(vhs.labelColor == rgb(0xFF5CA8))
        #expect(vhs.barEdgeColor.replacingAlpha(1) == rgb(0xFF5CA8) && byte(vhs.barEdgeColor.alpha) == 0x99)
        guard case let .scanlines(band, width, line) = vhs.groundPattern else {
            Issue.record("VHS Night must have scanlines")
            return
        }
        #expect(band == 2 && width == 1)
        #expect(line.replacingAlpha(1) == rgb(0xFFFFFF) && byte(line.alpha) == 0x0A)
    }

    @Test func addedDetectiveFileCharacterMatchesKotlin() {
        let character = DesignTokens.detective.character
        #expect(character.accentSelection)
        #expect(character.labelColor == rgb(0x8E2219))
        #expect(character.barEdgeColor == rgb(0xB89E6A))
        guard case let .grain(_, _, color) = character.groundPattern else {
            Issue.record("Detective File must have paper grain")
            return
        }
        #expect(color == rgb(0x5C3E14, alpha: 0.13))
        withKnownIssue("Detective File ground-pattern alpha is 0.13 in tokens and 33/255 in Kotlin") {
            #expect(color.alpha == 33.0 / 255)
        }
    }

    @Test func addedMaterialTypographyMatchesKotlin() {
        func check(_ role: AppTextStyle, _ size: CGFloat, _ lineHeight: CGFloat, _ weight: Int, _ spacing: CGFloat,
                   sourceLocation: SourceLocation = #_sourceLocation) {
            #expect(role.size == size, sourceLocation: sourceLocation)
            #expect(role.lineHeight == lineHeight, sourceLocation: sourceLocation)
            #expect(role.weight == weight, sourceLocation: sourceLocation)
            #expect(role.family == .sans, sourceLocation: sourceLocation)
            #expect(role.letterSpacingEm == spacing, sourceLocation: sourceLocation)
            #expect(role.group == "material", sourceLocation: sourceLocation)
        }
        check(AppMaterialTypography.displayLarge, 57, 60, 800, -0.06)
        check(AppMaterialTypography.displayMedium, 48, 52, 800, -0.06)
        check(AppMaterialTypography.displaySmall, 36, 40, 800, -0.055)
        check(AppMaterialTypography.headlineLarge, 32, 37, 800, -0.045)
        check(AppMaterialTypography.headlineMedium, 28, 33, 790, -0.045)
        check(AppMaterialTypography.headlineSmall, 24, 29, 790, -0.04)
        check(AppMaterialTypography.titleLarge, 22, 27, 790, -0.038)
        check(AppMaterialTypography.titleMedium, 16, 22, 690, -0.0225)
        check(AppMaterialTypography.titleSmall, 14, 20, 690, -0.02)
        check(AppMaterialTypography.bodyLarge, 16, 22, 520, -0.018)
        check(AppMaterialTypography.bodyMedium, 14, 20, 510, -0.012)
        check(AppMaterialTypography.bodySmall, 12, 16, 510, -0.015)
        check(AppMaterialTypography.labelLarge, 14, 20, 690, -0.02)
        check(AppMaterialTypography.labelMedium, 12, 16, 650, -0.015)
        check(AppMaterialTypography.labelSmall, 11, 16, 650, -0.015)
    }

    @Test func addedMaterialShapesMatchKotlin() {
        #expect(AppMaterialShapes.extraSmall == 6)
        #expect(AppMaterialShapes.small == 12)
        #expect(AppMaterialShapes.medium == 12)
        #expect(AppMaterialShapes.large == 20)
        #expect(AppMaterialShapes.extraLarge == 20)
    }
}
