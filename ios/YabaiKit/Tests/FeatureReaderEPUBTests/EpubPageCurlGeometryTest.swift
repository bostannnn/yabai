import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubPageCurlGeometryTest {
    private let view = ReaderIntRect(left: 0, top: 0, right: 1200, bottom: 1800)
    @Test("single page turns forward from the reading-start edge and comes back over it")
    func test1() throws {
        let forward = try #require(resolveEpubPageCurlTurn(view, twoPageSpread: false, rightToLeft: false, target: .Next))
        let backward = try #require(resolveEpubPageCurlTurn(view, twoPageSpread: false, rightToLeft: false, target: .Previous))
        #expect(forward.paperBounds == view)
        #expect(forward.bookBounds == view)
        #expect(abs(forward.sheet.hingeX) < 0.0001)
        #expect(abs(forward.sheet.outward - 1) < 0.0001)
        #expect(forward.follow == .Edge)
        #expect(!forward.backIsFacingPage)
        #expect(backward.follow == .Fold)
        #expect(backward.sheetIsAdjacentPage)
    }
    @Test("right to left single page is hinged on the right")
    func test2() throws {
        let forward = try #require(resolveEpubPageCurlTurn(view, twoPageSpread: false, rightToLeft: true, target: .Next))
        #expect(abs(forward.sheet.hingeX - 1200) < 0.0001)
        #expect(abs(forward.sheet.outward + 1) < 0.0001)
    }
    @Test("spread turns its outgoing half over the middle and shows the facing page on its back")
    func test3() throws {
        let forward = try #require(resolveEpubPageCurlTurn(view, twoPageSpread: true, rightToLeft: false, target: .Next))
        let backward = try #require(resolveEpubPageCurlTurn(view, twoPageSpread: true, rightToLeft: false, target: .Previous))
        let rtl = try #require(resolveEpubPageCurlTurn(view, twoPageSpread: true, rightToLeft: true, target: .Next))
        #expect(forward.paperBounds == ReaderIntRect(left: 600, top: 0, right: 1200, bottom: 1800))
        #expect(forward.bookBounds == view)
        #expect(abs(forward.sheet.hingeX - 600) < 0.0001)
        #expect(abs(forward.sheet.outward - 1) < 0.0001)
        #expect(forward.follow == .Edge)
        #expect(forward.backIsFacingPage)
        #expect(backward.paperBounds == ReaderIntRect(left: 0, top: 0, right: 600, bottom: 1800))
        #expect(abs(backward.sheet.hingeX - 600) < 0.0001)
        #expect(abs(backward.sheet.outward + 1) < 0.0001)
        #expect(backward.follow == .Edge)
        #expect(rtl.paperBounds == ReaderIntRect(left: 0, top: 0, right: 600, bottom: 1800))
        #expect(abs(rtl.sheet.outward + 1) < 0.0001)
    }
    @Test("an empty view has no turn")
    func test4() throws {
        #expect(resolveEpubPageCurlTurn(ReaderIntRect(left: 0, top: 0, right: 0, bottom: 0), twoPageSpread: false, rightToLeft: false, target: .Next) == nil)
    }
}
