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
        #expect(AppTypography.displayTitle.lineHeight == 30)
    }
    @Test func compactRolesKeepLoopTrackingAndWeights() {
        #expect(AppTypography.displayTitle == DesignTokens.Typography.displayTitle.adjusted(size: 26, lineHeight: 30))
        #expect(AppTypography.periodTitle == DesignTokens.Typography.periodTitle.adjusted(size: 26, lineHeight: 32))
        #expect(AppTypography.sectionHeading == DesignTokens.Typography.sectionHeading)
        #expect(AppTypography.sectionCount.size == 15)
        #expect(AppTypography.sectionCount.lineHeight == 20)
        #expect(AppTypography.sectionCount.weight == 650)
        #expect(AppTypography.chip == DesignTokens.Typography.button)
        #expect(AppTypography.dialogAction == DesignTokens.Typography.button)
    }

    @Test func manropeRegistersIdempotently() {
        #expect(AppFonts.register()); #expect(AppFonts.register())
        #expect(AppFonts.postScriptName == "Manrope-ExtraLight")
        for weight in [510, 560, 690, 780, 800] {
            let face = AppFonts.face(size: 14, weight: weight)
            #expect(face != nil)
            if let face {
                let variation = CTFontCopyVariation(face) as? [NSNumber: NSNumber]
                #expect(variation?[NSNumber(value: 0x77676874)]?.intValue == weight)
                #expect(CTFontGetSize(face) == 14)
            }
        }
    }
    @Test func bookAndComicTitlesShareOneFaceAndCyrillicUsesSystemSerif() {
        let base = DesignTokens.Typography.panelTitle
        let book = AppBookType.title("Salt", style: base)
        #expect(book.family == .book && book.weight == LoopType.title.weight)
        #expect(book.letterSpacingEm == nil)
        #expect(book.loopBookFace != nil)
        #expect(AppBookType.title(base, comic: true) == book)
        let mixed = AppBookType.title("Salt · Соль", style: LoopType.title)
        #expect(mixed.family == .book && mixed.loopBookFace == nil)
        #expect(mixed.letterSpacingEm == LoopType.title.letterSpacingEm)
        #expect(LoopType.caption.family == .sans)
    }
}
