import SwiftUI
import Testing
@testable import YabaiUI

struct LoopColorsTest {
    @Test func resolvesEveryFixedPalette() {
        #expect(LoopColors.palettes.count == 11)
        for theme in DesignTokens.themes {
            var environment = EnvironmentValues()
            environment.appTheme = theme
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
            let inks = [palette.onBackground, palette.muted, palette.action, palette.positive,
                        palette.alert, palette.highlight, palette.danger]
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
