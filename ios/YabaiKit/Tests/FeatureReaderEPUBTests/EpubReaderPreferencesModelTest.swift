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
    @Test("text size steps by a tenth on clean values and stops at the ends")
    func test3() throws {
        for (value, direction, expected) in [(1.0, 1, 1.1), (1.0, -1, 0.9), (1.14, 1, 1.2), (EpubFontSizeMax, 1, EpubFontSizeMax), (EpubFontSizeMin, -1, EpubFontSizeMin), (2.35, 1, EpubFontSizeMax)] {
            #expect(abs(try stepEpubFontSize(value, direction: direction) - expected) < 1e-9)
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
