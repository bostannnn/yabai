import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubSameFileLinksTest {
    private let chapter = "OEBPS/Text/part0005.html"
    @Test("an anchor in the page's file becomes a link into that file")
    func test1() throws {
        let link = try #require(epubSameFileLink(chapter, "#ref1fm1"))
        #expect(link.href == "OEBPS/Text/part0005.html#ref1fm1")
        #expect(epubFragment(link.href) == "ref1fm1")
        #expect(epubRemoveFragment(link.href) == chapter)
    }
    @Test("an encoded anchor keeps its id")
    func test2() throws {
        #expect(epubSameFileLink(chapter, "#note-%C3%A9").flatMap { epubFragment($0.href) } == "note-é")
    }
    @Test("no anchor, no link")
    func test3() throws {
        #expect(epubSameFileLink(chapter, "") == nil)
        #expect(epubSameFileLink(chapter, "#") == nil)
        #expect(epubSameFileLink(chapter, "ref1fm1") == nil)
    }
    @Test("the bridge hands the link on")
    func test4() throws {
        var received: [EpubLink] = []
        let bridge = EpubSameFileLinkBridge(resource: chapter, onLink: { received.append($0) })
        bridge.onLink("#ref2fm1")
        bridge.onLink("")
        #expect(received.map(\.href) == ["OEBPS/Text/part0005.html#ref2fm1"])
    }
}
