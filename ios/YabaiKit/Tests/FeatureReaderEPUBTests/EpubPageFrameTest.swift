import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubPageFrameTest {

    @Test("strips are 56 dp on a tablet and 40 on a phone")
    func test1() throws {
        #expect(epubViewportSpacing(isLandscape: false, isCompact: false).containerInset == 56)
        #expect(epubViewportSpacing(isLandscape: true, isCompact: false).containerInset == 56)
        #expect(epubViewportSpacing(isLandscape: false, isCompact: true).containerInset == 40)
    }
    @Test("a page is headed by its chapter, a spread by the book and the chapter")
    func test2() throws {
        #expect(buildEpubPageHeads("The Lantern Keepers", " Chapter 1 ", isSpread: false, isChapterStart: false) == ["Chapter 1"])
        #expect(buildEpubPageHeads("The Lantern Keepers", "Chapter 1", isSpread: true, isChapterStart: false) == ["The Lantern Keepers", "Chapter 1"])
    }
    @Test("no heads on a chapter's first page or without a chapter")
    func test3() throws {
        #expect(buildEpubPageHeads("The Lantern Keepers", "Chapter 1", isSpread: false, isChapterStart: true).isEmpty)
        #expect(buildEpubPageHeads("The Lantern Keepers", nil, isSpread: true, isChapterStart: false).isEmpty)
        #expect(buildEpubPageHeads("The Lantern Keepers", "  ", isSpread: false, isChapterStart: false).isEmpty)
    }
}
