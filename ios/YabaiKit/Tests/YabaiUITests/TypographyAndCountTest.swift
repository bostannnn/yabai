import Foundation
import SwiftUI
import CoreText
import Testing
@testable import YabaiUI

struct TypographyAndCountTest {
    @Test func appCountMatchesLocaleUSIntegerFormatting() {
        let cases: [(Int32, String)] = [(0,"0"),(7,"7"),(999,"999"),(1000,"1,000"),(12345,"12,345"),(1234567,"1,234,567"),(-1234,"-1,234"),(.max,"2,147,483,647"),(.min,"-2,147,483,648")]
        for (value, expected) in cases { #expect(appCount(value) == expected) }
    }
    @Test @MainActor func everyTextStyleRendersItsTokenLineHeight() throws {
        let styles = DesignTokens.Typography.all.map(\.value) + [
            AppTypography.displayTitle, AppTypography.periodTitle, AppTypography.sectionHeading,
            AppTypography.sectionCount, AppTypography.chip, AppTypography.dialogTitle, AppTypography.dialogAction
        ]
        for style in styles {
            let single = ImageRenderer(content: Text("Ag").appTextStyle(style))
            let double = ImageRenderer(content: Text("Ag\nAg").appTextStyle(style))
            single.scale = 1; double.scale = 1
            let one = try #require(single.cgImage)
            let two = try #require(double.cgImage)
            // Identical lines: the rendered height increment is the baseline-to-baseline distance.
            #expect(abs(CGFloat(two.height - one.height) - style.lineHeight) <= 1,
                    "\(style.size)pt / \(style.lineHeight) line height: rendered increment \(two.height - one.height)")
        }
        #expect(DesignTokens.Typography.bodyMedium.lineHeight == 20)
        #expect(DesignTokens.Typography.panelTitle.lineHeight == 26)
        #expect(AppTypography.displayTitle.lineHeight == 36)
    }
    @Test func manropeRegistersIdempotently() {
        #expect(AppFonts.register()); #expect(AppFonts.register())
        #expect(AppFonts.postScriptName == "Manrope-ExtraLight")
        for weight in [400, 500, 600, 700] {
            let face = AppFonts.face(size: 14, weight: weight)
            #expect(face != nil)
            if let face {
                let variation = CTFontCopyVariation(face) as? [NSNumber: NSNumber]
                #expect(variation?[NSNumber(value: 0x77676874)]?.intValue == weight)
                #expect(CTFontGetSize(face) == 14)
            }
        }
    }
    @Test func bookTitlesKeepRegularOtherwiseMedium() {
        #expect(AppBookType.title(DesignTokens.Typography.bodyMedium).weight == 400)
        #expect(AppBookType.title(AppTypography.displayTitle).weight == 500)
        #expect(AppBookType.title(AppTypography.displayTitle).family == .book)
        #expect(AppBookType.title(AppTypography.displayTitle, comic: true).family == .sans)
        #expect(AppBookType.title(DesignTokens.Typography.bodyMedium, comic: true).weight == 500)
    }
}
