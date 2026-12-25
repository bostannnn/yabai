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
