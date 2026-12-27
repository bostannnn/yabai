import SwiftUI
import Testing
import YabaiUI
@testable import FeatureReaderCore

struct ReaderBarsOverDarkTests {
  @Test func aLightThemesBarsOverAComicAreDarkAndReadable() {
    for theme in DesignTokens.themes {
      var environment = EnvironmentValues()
      environment.appTheme = theme
      let panel = environment.readerBarTokens
      environment.readerBarsOverDark = true
      let bars = environment.readerBarTokens.colors
      let ground = bars.fallbackPage.readerLuminance
      #expect(ground < 0.1, "\(theme.id)")
      if theme.colors.background.readerLuminance < 0.5 {
        #expect(bars == panel.colors)
      } else {
        #expect(bars.fallbackPage == theme.colors.inverseSurface)
        #expect(bars.accent == theme.colors.inversePrimary)
        #expect(bars.primaryText == theme.colors.inverseOnSurface)
      }
      for (ink, least) in [(bars.primaryText, 7.0), (bars.secondaryText, 4.5),
                            (bars.accent, 4.5), (bars.track, 1.5)] {
        #expect((ink.readerLuminance + 0.05) / (ground + 0.05) >= least, "\(theme.id) \(ink)")
      }
      #expect((bars.accent.readerLuminance + 0.05) / (bars.onAccent.readerLuminance + 0.05) >= 4.5)
      environment.readerBarsOverDark = false
      #expect(environment.readerBarTokens == panel)
    }
  }
}

extension ReaderBarsOverDarkTests {
    @Test func loopAndNativeBarsUseEachThemesOwnDarkGroundAndReadableInk() {
        #expect(DesignTokens.themes.count == 11)
        for theme in DesignTokens.themes {
            var environment = EnvironmentValues()
            environment.appTheme = theme.overDarkPages
            let dark = environment.appTheme
            let bars = environment.readerBarTokens.colors
            let loop = environment.loopColors
            #expect(dark.isDark)
            #expect(dark.id == theme.id)
            #expect(dark.overDarkPages == dark)
            if theme.isDark {
                #expect(theme == dark)
            } else {
                #expect(dark.colors.background == theme.colors.inverseSurface)
                #expect(bars.primaryText == theme.colors.inverseOnSurface)
                #expect(bars.accent == theme.colors.inversePrimary)
                #expect(loop.background == dark.colors.background.color)
                #expect(loop.action == theme.colors.inversePrimary.color)
                #expect(loop.muted == dark.colors.onSurfaceVariant.color)
                #expect(loop.raised == dark.colors.surfaceContainerHigh.color)
            }
            func luminance(_ color: Color) -> Double {
                let rgb = color.resolve(in: environment)
                return Double(rgb.linearRed) * 0.2126 + Double(rgb.linearGreen) * 0.7152 + Double(rgb.linearBlue) * 0.0722
            }
            for (background, ink, muted, accent) in [
                (loop.background, loop.onBackground, loop.muted, loop.action),
                (bars.fallbackPage.color, bars.primaryText.color, bars.secondaryText.color, bars.accent.color)
            ] {
                let ground = luminance(background)
                #expect(ground < 0.1, "\(theme.id)")
                for (color, ratio) in [(ink, 7.0), (muted, 4.5), (accent, 4.5)] {
                    #expect((luminance(color) + 0.05) / (ground + 0.05) >= ratio, "\(theme.id) \(color)")
                }
            }
        }
    }
}
