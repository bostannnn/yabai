import Foundation
import Testing
@testable import YabaiUI
@testable import FeatureReaderEPUB

struct EpubFolioTests {
    @Test func spreadCountsWhatIsLeftFromTheRightPage() {
        #expect(epubPositionCounter(5, total: 10, second: 6) == "5–6 / 10")
        #expect(epubFolioLabel(5, total: 10, second: 6) == "5–6 / 10\u{2003} · \u{2003}4 left")
        #expect(epubFolioLabel(1, total: 2, second: 2) == "1–2 / 2\u{2003} · \u{2003}0 left")
        #expect(epubFolioLabel(10, total: 10, second: nil) == "10 / 10\u{2003} · \u{2003}0 left")
    }

    @Test func theChapterIsCountedAndTheBookStandsInWhileItIsUnknown() {
        #expect(epubFolioLabel(225, total: 684, second: nil, chapterLeft: 6) == "225 / 684\u{2003} · \u{2003}6 left in chapter")
        #expect(epubFolioLabel(5, total: 10, second: 6, chapterLeft: 0) == "5–6 / 10\u{2003} · \u{2003}End of chapter")
        #expect(epubFolioLabel(225, total: 684, second: nil, chapterLeft: nil) == "225 / 684\u{2003} · \u{2003}459 left")
    }

    @Test func theLastSpreadIsTheEndOfTheBookInTheDockToo() {
        #expect(epubDockProgress(progress: 0.9, position: epubLastVisiblePage(9, total: 10, second: 10), pageCount: 10) == 1)
        #expect(epubDockProgress(progress: 0.7, position: epubLastVisiblePage(7, total: 10, second: 8), pageCount: 10) == 0.7)
        #expect(epubLastVisiblePage(0, total: 10, second: 1) == 0)
    }

    @MainActor @Test func lastSpreadOnlyChangesTheDisplayedProgress() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.configure(window: .init(width: 1180, height: 820), safeArea: .init(), appBackgroundIsLight: true)
        h.screen.currentPage = 9
        h.screen.secondSpreadPage = 10
        h.screen.currentProgress = 0.9
        #expect(h.screen.chromePosition(preview: nil).progress == 1)
        #expect(h.screen.currentPage == 9 && h.screen.currentProgress == 0.9)
        #expect(h.screen.chromePosition(preview: 0.5).progress == 0.5)
    }

    @MainActor @Test func rtlScrubbingAndDrawingAreInverseEvenAtTheEdges() {
        func fraction(_ value: Float, reversed: Bool) -> Float {
            let slider = LoopReaderProgress(value: 0, reversed: reversed, percent: "", position: "",
                                            onPreview: { _ in }, onSelected: { _ in })
            // The knob's centre runs from one reach inside the track to one reach before its end.
            let reach = LoopReaderProgress.knobReach
            return slider.target(reach + CGFloat(value) * 100, 100 + 2 * reach)
        }
        #expect(fraction(-0.2, reversed: true) == 1)
        #expect(fraction(1.2, reversed: true) == 0)
        #expect(fraction(0.25, reversed: true) == 0.75)
        #expect(fraction(0.25, reversed: false) == 0.25)
        #expect(fraction(fraction(0.25, reversed: true), reversed: true) == 0.25)
    }

    @Test func repeatedBlankOrOutOfRangeColumnsDoNotAddPages() {
        for second in [nil, 4, 5, 11] {
            #expect(epubFolioLabel(5, total: 10, second: second) == "5 / 10\u{2003} · \u{2003}5 left")
            #expect(epubLastVisiblePage(5, total: 10, second: second) == 5)
        }
        #expect(epubFolioLabel(0, total: 10, second: 1) == nil)
        #expect(epubFolioLabel(1, total: 0, second: nil) == nil)
        #expect(epubFolioLabel(11, total: 10, second: nil) == nil)
    }
}
