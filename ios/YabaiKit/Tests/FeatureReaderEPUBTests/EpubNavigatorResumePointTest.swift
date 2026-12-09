import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

@MainActor
struct EpubNavigatorResumePointTest {
    private let openedAt = EpubLocator(href: "/chapter-1.xhtml", mediaType: "application/xhtml+xml", locations: .init(progression: 0.1))
    @Test("the first navigator opens at the restored position")
    func test1() throws {
        #expect(EpubNavigatorResumePoint().startLocator(openedAt) == openedAt)
    }
    @Test("a navigator rebuilt for a layout change opens where the old one stopped")
    func test2() throws {
        let point = EpubNavigatorResumePoint()
        _ = point.startLocator(openedAt)
        let readTo = EpubLocator(href: "/chapter-4.xhtml", mediaType: "application/xhtml+xml", locations: .init(progression: 0.6))
        point.onNavigatorRemoved(readTo)
        #expect(point.startLocator(openedAt) == readTo)
    }
}
