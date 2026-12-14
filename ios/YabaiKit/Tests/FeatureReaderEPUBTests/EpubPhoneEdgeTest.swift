import FeatureReaderCore
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubPhoneEdgeTest {
    @Test func leftEdgeReservedForBackButTapStillReachesNavigator() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Slide }
        _ = try await h.navigator.go(to: epubScreenLocator(5), animated: false)
        let start = ReaderOffset(x: 10, y: 426)
        let edge = try #require(ReaderLeftEdge(start: start))
        #expect(edge.leavesBook(translation: .init(x: 180, y: 5)))
        #expect(edge.yieldsPageGesture(at: .init(x: 190, y: 431)))
        #expect(!edge.leavesBook(translation: .zero))
        #expect(!edge.yieldsPageGesture(at: start))
        try await h.screen.tap(x: start.x, width: Float(h.screen.window.width))
        #expect(h.screen.currentPage == 4)
    }

    @Test func curlReceivesInsideSwipeButYieldsEdge() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        _ = try await h.navigator.go(to: epubScreenLocator(5), animated: false)
        let source = ReaderTouchSource(onSamples: h.screen.curl.receive, onCancel: h.screen.curl.cancel)
        func swipe(from x: Float) -> ReaderTouchSource.Disposition {
            let start = ReaderOffset(x: x, y: 426)
            let end = ReaderOffset(x: 350, y: 426)
            let edge = ReaderLeftEdge(start: start)
            _ = source.route([.init(id: 1, position: start, pressed: true, timeMillis: 0)],
                edge: edge, windowPoint: start)
            let result = source.route([.init(id: 1, position: end, pressed: true, timeMillis: 80)],
                edge: edge, windowPoint: end)
            if result != .yieldToBack {
                _ = source.route([.init(id: 1, position: end, pressed: false, timeMillis: 90)],
                    edge: edge, windowPoint: end)
            }
            return result
        }
        let edgeSwipe = swipe(from: 10)
        #expect(edgeSwipe == .yieldToBack)
        #expect(h.screen.curl.machine.request == nil)
        #expect(h.screen.currentPage == 5)
        let pageSwipe = swipe(from: 30)
        #expect(pageSwipe == .consume)
        try await h.frames { h.screen.currentPage == 4 && h.screen.curl.session == nil }
        #expect(h.navigator.moves.count == 2)
    }
}
