import Testing
@testable import FeatureReaderEPUB

struct EpubFolioTests {
    @Test func spreadCountsFromTheLeadingPosition() {
        #expect(epubPositionCounter(5, total: 10, second: 6) == "5–6 / 10")
        #expect(epubFolioLabel(5, total: 10, second: 6) == "5–6 / 10\u{2003} · \u{2003}5 left")
        #expect(epubFolioLabel(10, total: 10, second: nil) == "10 / 10\u{2003} · \u{2003}0 left")
    }

    @Test func repeatedBlankOrOutOfRangeColumnsDoNotAddPages() {
        for second in [nil, 4, 5, 11] {
            #expect(epubFolioLabel(5, total: 10, second: second) == "5 / 10\u{2003} · \u{2003}5 left")
        }
        #expect(epubFolioLabel(0, total: 10, second: 1) == nil)
        #expect(epubFolioLabel(1, total: 0, second: nil) == nil)
        #expect(epubFolioLabel(11, total: 10, second: nil) == nil)
    }
}
