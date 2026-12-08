import Testing
@testable import YabaiUI

struct AppCoverColorsTest {
    private let dusk = AppCoverSwatches(ambient: Int32(bitPattern: 0xFF2B2F4E), ambientSecond: Int32(bitPattern: 0xFF5D3C50), accent: Int32(bitPattern: 0xFFE07A62))
    private let themePrimary = AppRGBA(argb: Int32(bitPattern: 0xFFB7C7D9))
    private let themeOnPrimary = AppRGBA(argb: Int32(bitPattern: 0xFF1B2733))
    private func colors(_ dark: Bool, swatches: AppCoverSwatches? = nil) -> AppCoverColors { appCoverColors(swatches ?? dusk, dark: dark, fallbackAccent: themePrimary, fallbackOnAccent: themeOnPrimary) }
    @Test("hsl survives a round trip") func hslSurvivesARoundTrip() {
        for value: UInt32 in [0xFF2B2F4E, 0xFFF0AA9E, 0xFF000000, 0xFFFFFFFF, 0xFF3A8F2C] {
            let argb = Int32(bitPattern: value), back = Hsl.of(Int32(bitPattern: value)).toArgb()
            for shift in [16, 8, 0] { #expect(abs(((argb >> shift) & 255) - ((back >> shift) & 255)) <= 1) }
        }
    }
    @Test("dark themes get deep tints and a light accent with dark text") func darkThemesGetDeepTintsAndALightAccentWithDarkText() {
        let c = colors(true)
        #expect(abs(Hsl.of(c.tintStart.toArgb()).l - 0.25) <= 0.01)
        #expect(abs(Hsl.of(c.tintEnd.toArgb()).l - 0.30) <= 0.01)
        #expect(abs(Hsl.of(c.accent.toArgb()).l - 0.75) <= 0.01)
        #expect(contrastRatio(c.accent.toArgb(), c.onAccent.toArgb()) >= 4.5)
        #expect(contrastRatio(c.tintEnd.toArgb(), c.content.toArgb()) >= 4.5)
        #expect(abs(Hsl.of(Int32(bitPattern: 0xFFE07A62)).h - Hsl.of(c.accent.toArgb()).h) <= 3)
    }
    @Test("light themes get pale tints and a dark accent with white text") func lightThemesGetPaleTintsAndADarkAccentWithWhiteText() {
        let c = colors(false)
        #expect(abs(Hsl.of(c.tintStart.toArgb()).l - 0.90) <= 0.01)
        #expect(abs(Hsl.of(c.accent.toArgb()).l - 0.35) <= 0.01)
        #expect(c.onAccent == AppRGBA(argb: -1))
        #expect(contrastRatio(c.tintStart.toArgb(), c.content.toArgb()) >= 4.5)
    }
    @Test("a light theme's selected container stands off the cream track") func aLightThemesSelectedContainerStandsOffTheCreamTrack() {
        let c = colors(false)
        #expect(abs(Hsl.of(c.accentContainer.toArgb()).l - 0.80) <= 0.01)
        #expect(contrastRatio(Int32(bitPattern: 0xFFFBF1E6), c.accentContainer.toArgb()) >= 1.3)
        #expect(contrastRatio(c.accentContainer.toArgb(), c.onAccentContainer.toArgb()) >= 7)
    }
    @Test("a cover without an accent keeps the theme's") func aCoverWithoutAnAccentKeepsTheThemes() {
        let c = colors(true, swatches: AppCoverSwatches(ambient: dusk.ambient, ambientSecond: dusk.ambientSecond, accent: nil))
        #expect(c.accent.toArgb() == themePrimary.toArgb()); #expect(c.onAccent.toArgb() == themeOnPrimary.toArgb())
    }
    @Test("an accent whose text would be too faint keeps the theme's") func anAccentWhoseTextWouldBeTooFaintKeepsTheThemes() {
        let c = colors(false, swatches: AppCoverSwatches(ambient: dusk.ambient, ambientSecond: dusk.ambientSecond, accent: Int32(bitPattern: 0xFFFFFF00)))
        #expect(contrastRatio(c.accent.toArgb(), c.onAccent.toArgb()) >= 4.5)
    }
    @Test("contrast ratio follows WCAG") func contrastRatioFollowsWCAG() {
        #expect(abs(contrastRatio(Int32(bitPattern: 0xFF000000), -1) - 21) <= 0.01)
        #expect(abs(contrastRatio(Int32(bitPattern: 0xFF777777), Int32(bitPattern: 0xFF777777)) - 1) <= 0.001)
    }
    @Test func hslUsesTruncationAndFloatArithmetic() {
        #expect(Hsl(h: 0, s: 0, l: 0.5).toArgb() == Int32(bitPattern: 0xFF7F7F7F))
        #expect(Hsl(h: -60, s: 1, l: 0.5).toArgb() == Int32(bitPattern: 0xFFFF00FF))
        #expect(Hsl(h: 360, s: 1, l: 0.5).toArgb() == Int32(bitPattern: 0xFFFF0000))
        #expect(colors(true).track.toArgb() == Int32(bitPattern: 0x2EFFFFFF))
    }
}
