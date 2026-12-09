import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubNoteParserTest {

    @Test("a parser that refuses the safety switches still parses book pages")
    func test1() throws {
        // XMLParser has no throwing DocumentBuilderFactory feature switches. Exercise the
        // same namespace-aware document path; its external entity policy is always .never.
        let document = try #require(epubParseDocument(#"<html xmlns="http://www.w3.org/1999/xhtml"><body><p id="ref1">1. A note.</p></body></html>"#))
        #expect(document.textContent == "1. A note.")
    }
}
