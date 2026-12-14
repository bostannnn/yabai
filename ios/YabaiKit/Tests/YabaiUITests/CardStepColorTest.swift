import Testing
@testable import YabaiUI

private func rgb(_ hex: UInt32) -> AppRGBA {
    AppRGBA(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
}
struct CardStepColorTest {
    @Test func `the card stands one step from a dark ground and a light one`() {
        for (ground, ink) in [(0x101214,0xe7eaee), (0x000000,0xffffff), (0xf7ebd8,0x211a12), (0xfffdf6,0x15171c)] as [(UInt32, UInt32)] {
            let contrast = contrastRatio(rgb(ground), cardStepColor(ground: rgb(ground), ink: rgb(ink)))
            #expect(contrast >= CardStepContrast && contrast < 1.3)
        }
    }
    @Test func `the card moves toward the text colour`() {
        #expect(cardStepColor(ground: rgb(0x101214), ink: rgb(0xffffff)).red > rgb(0x101214).red)
        #expect(cardStepColor(ground: rgb(0xfff8f0), ink: rgb(0)).red < rgb(0xfff8f0).red)
    }
    @Test func faintTextRetainsContrastOnDetectiveGround() {
        let theme = DesignTokens.detective
        let card = cardStepColor(ground: theme.colors.background, ink: theme.colors.onBackground, faintText: theme.colors.onSurfaceVariant)
        #expect(contrastRatio(theme.colors.onSurfaceVariant, card) >= 4.5)
        #expect(contrastRatio(theme.colors.background, card) >= CardStepContrast)
    }
}
