import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubReaderPreferencesModelTest {

    @Test("pages choice is Auto while the orientation default is on, whatever the stored mode")
    func test1() throws {
        for mode in EpubReaderLayoutMode.allCases { #expect(epubPagesChoice(useOrientationLayoutDefault: true, layoutMode: mode) == .Auto) }
    }
    @Test("pages choice maps each fixed layout and back")
    func test2() throws {
        for mode in EpubReaderLayoutMode.allCases { #expect(epubPagesChoice(useOrientationLayoutDefault: false, layoutMode: mode).layoutMode == mode) }
    }
    @Test("iOS text size steps by five percentage points and stops at the ends")
    func test3() throws {
        for (value, direction, expected) in [
            (1.0, 1, 1.05), (1.0, -1, 0.95), (1.14, 1, 1.19),
            (2.4, 1, 2.4), (0.8, -1, 0.8), (2.35, 1, 2.4),
            (2.39, 1, 2.4), (0.81, -1, 0.8)
        ] {
            #expect(try stepEpubFontSize(value, direction: direction) == expected)
        }
    }
    @Test("all 33 iOS sizes are reachable in both directions without drift")
    func fullSizeRange() throws {
        var value = 0.8
        let locale = Locale(identifier: "en_US")
        for direction in [1, -1] {
            let start = direction == 1 ? 80 : 240
            for index in 0...32 {
                let percent = start + direction * index * 5
                #expect(value == Double(percent) / 100)
                #expect(formatEpubFontSizeValue(value, locale: locale) == "\(percent)%")
                #expect(try canStepEpubFontSize(value, direction: direction) == (index < 32))
                value = try stepEpubFontSize(value, direction: direction)
            }
        }
    }
    @Test("stepper buttons disable at the range ends only")
    func test4() throws {
        #expect(try canStepEpubFontSize(1, direction: 1))
        #expect(try canStepEpubFontSize(1, direction: -1))
        #expect(try !canStepEpubFontSize(EpubFontSizeMax, direction: 1))
        #expect(try canStepEpubFontSize(EpubFontSizeMax, direction: -1))
        #expect(try !canStepEpubFontSize(EpubFontSizeMin, direction: -1))
        #expect(try canStepEpubFontSize(EpubFontSizeMin, direction: 1))
    }
    @Test("alignment segments are one short word each")
    func test5() throws {
        #expect(EpubReaderTextAlign.allCases.map(epubTextAlignLabel) == ["Auto", "Left", "Justify"])
    }
    @Test("typography mode wording")
    func test6() throws {
        #expect(epubTypographyModeLabel(.Original) == "Book's own")
        #expect(epubTypographyModeLabel(.Custom) == "Custom")
    }
    @Test("a value between steps shows as the nearest step")
    func test7() throws {
        #expect(try EpubMarginSteps.nearest(1.4).label == "Normal")
        #expect(try EpubMarginSteps.nearest(1.6).label == "Wide")
        #expect(try EpubParagraphSpacingSteps.nearest(0.4).label == "Small")
        #expect(try EpubParagraphIndentSteps.nearest(2.6).label == "Large")
    }
    @Test("line height moves in tenths inside its range and reads as a multiple")
    func test8() throws {
        #expect(abs(try snapEpubLineHeight(1.54) - 1.5) < 1e-9)
        #expect(try snapEpubLineHeight(0.4) == EpubLineHeightMin)
        #expect(try snapEpubLineHeight(3) == EpubLineHeightMax)
        #expect(formatEpubLineHeight(1.5, locale: Locale(identifier: "en_US")) == "1.5×")
    }
}
