import Testing
#if canImport(ReadiumNavigator)
import ReadiumNavigator
#endif
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubSpreadMarginsTest {

    @Test("a spread on a tablet gets book margins, a narrow window or a single page does not")
    func test1() throws {
        #expect(usesEpubSpreadMargins(isReflowableSpread: true, windowWidthDp: 1292))
        #expect(usesEpubSpreadMargins(isReflowableSpread: true, windowWidthDp: 1280))
        #expect(!usesEpubSpreadMargins(isReflowableSpread: true, windowWidthDp: 1000))
        #expect(!usesEpubSpreadMargins(isReflowableSpread: false, windowWidthDp: 1292))
    }
    @Test("each outer strip is as wide as a page's padding, so the middle matches an outer edge")
    func test2() throws {
        #expect(epubSpreadSideStrip(usesSpreadMargins: true, pageMargins: 1) == 32)
        #expect(epubSpreadSideStrip(usesSpreadMargins: true, pageMargins: 0.5) == 16)
        #expect(epubSpreadSideStrip(usesSpreadMargins: true, pageMargins: 2) == 64)
        #expect(epubSpreadSideStrip(usesSpreadMargins: true, pageMargins: nil) == 32)
        #expect(epubSpreadSideStrip(usesSpreadMargins: false, pageMargins: 1) == 0)
    }
    @Test("the spread's gutter goes to Readium only when asked")
    @MainActor func test3() {
        #expect(EpubNavigatorConfiguration().pageGutterPx == nil)
        let spread = EpubNavigatorConfiguration(pageGutterPx: EpubSpreadPageGutterPx)
        #expect(spread.pageGutterPx == EpubSpreadPageGutterPx)
        #if canImport(ReadiumNavigator)
        #expect((spread.readium(preferences: .init()).readiumCSSRSProperties.pageGutter as? CSSPxLength)?.value == EpubSpreadPageGutterPx)
        #endif
    }
}
