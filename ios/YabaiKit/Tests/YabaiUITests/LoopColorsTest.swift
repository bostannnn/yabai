import SwiftUI
import Testing
@testable import YabaiUI

struct LoopColorsTest {
    @Test func resolvesEveryFixedPalette() {
        #expect(LoopColors.palettes.count == 11)
        for theme in DesignTokens.themes {
            var environment = EnvironmentValues()
            environment.appTheme = theme
            #expect(abs(theme.controlAccent.readerLuminance - theme.colors.primary.readerLuminance) < 0.001)
            #expect(environment.loopColors.action == LoopColors.palettes[theme.id]?.action)
            #expect(environment.loopColors.highContrast == (theme.id == .highContrast))
        }
        #expect(LoopColors.palettes[.graphite]?.action == LoopColors.rgb(0xC9B6FF))
        #expect(LoopColors.palettes[.paper]?.background == LoopColors.rgb(0xFFF8F0))
        #expect(LoopType.title.loopBookFace != nil)
    }

    @Test func fixedThemeContrast() {
        let environment = EnvironmentValues()
        func luminance(_ color: Color) -> Float {
            let c = color.resolve(in: environment)
            return 0.2126 * c.linearRed + 0.7152 * c.linearGreen + 0.0722 * c.linearBlue
        }
        func contrast(_ ink: Color, _ surface: Color) -> Float {
            let a = luminance(ink) + 0.05
            let b = luminance(surface) + 0.05
            return max(a, b) / min(a, b)
        }
        for (id, palette) in LoopColors.palettes {
            func composite(_ ink: Color, over base: Color) -> Color {
                let c = ink.resolve(in: environment)
                let solid = Color(.sRGB, red: Double(c.red), green: Double(c.green), blue: Double(c.blue))
                return base.mix(with: solid, by: Double(c.opacity), in: .device)
            }
            let ground = id == .oled ? palette.surfaceContainer : palette.highContrast ? palette.raised : palette.background
            let ring = composite(palette.emptyCheckRing, over: ground)
            #expect(contrast(ring, ground) >= 3, "Unchecked on \(id)")
            let filter = palette.filterInk(selected: true)
            let wash = composite(filter.background, over: ground)
            #expect(contrast(filter.label, wash) >= 4.5, "Filter label on \(id)")
            #expect(contrast(filter.count, wash) >= 4.5, "Filter count and status caption on \(id)")
            #expect(contrast(palette.onDisabledAction, palette.disabledAction) >= 3, "Disabled on \(id)")
            #expect(palette.disabledAction != palette.action)
            #expect(palette.onDisabledAction != palette.onBackground)
            if id == .paper {
                let pill = palette.raised.mix(with: palette.onBackground, by: 0.13, in: .device)
                let active = contrast(DesignTokens.paper.loopTabTint, pill)
                #expect(active >= 4.5)
                #expect(active >= contrast(palette.muted, palette.background))
            }
            let inks = [palette.onBackground, palette.muted, palette.action, palette.positive,
                        palette.alert, palette.highlight, palette.danger]
            #expect(contrast(palette.key, palette.soft) >= 4.5, "Secondary action on \(id)")
            #expect(contrast(palette.muted, palette.soft) >= 4.5, "Placeholder on \(id)")
            for surface in [palette.background, palette.soft, palette.raised] {
                let selected = surface.mix(with: palette.action, by: 0.13, in: .device)
                #expect(contrast(palette.onWash, selected) >= 4.5, "Selected label on \(id)")
                #expect(contrast(palette.mutedOnWash, selected) >= 4.5, "Selected supporting text on \(id)")
            }
            for surface in [palette.background, palette.raised] {
                for ink in inks {
                    #expect(contrast(ink, surface) >= 4.5, "Text on \(id)")
                }
            }
            #expect(contrast(palette.onAction, palette.action) >= 4.5, "Action on \(id)")
            #expect(contrast(palette.onPrimary, palette.primary) >= 4.5, "Primary on \(id)")
        }
    }

    @Test func readerPapersKeepBodyContrast() {
        #expect(ReaderPageColor.allCases.count == 5)
        for paper in ReaderPageColor.allCases {
            let a = paper.colors.page.readerLuminance + 0.05
            let b = paper.colors.text.readerLuminance + 0.05
            #expect(max(a, b) / min(a, b) >= 10, "Reader paper \(paper)")
        }
    }
}
