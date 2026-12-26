import FeatureReaderCore
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubEndSwipeTests {
    @Test func theWayOnFollowsTheBookAndTheLayout() {
        #expect(epubEndSwipe(continuous: false, rightToLeft: false) == .Left)
        #expect(epubEndSwipe(continuous: false, rightToLeft: true) == .Right)
        #expect(epubEndSwipe(continuous: true, rightToLeft: false) == .Up)
        #expect(epubEndSwipe(continuous: true, rightToLeft: true) == .Up)
    }

    @Test func onlyASwipeOnwardFinishes() {
        #expect(swipe(.Left, to: .init(x: -120, y: 10)) && !swipe(.Left, to: .init(x: 120, y: 10)))
        #expect(swipe(.Right, to: .init(x: 120, y: -10)) && !swipe(.Right, to: .init(x: -120, y: -10)))
        #expect(swipe(.Up, to: .init(x: 10, y: -120)) && !swipe(.Up, to: .init(x: 10, y: 120)))
    }

    @Test func aTapAShortDragOrASlantedOneDoesNot() {
        #expect(!swipe(.Left, to: .zero))
        #expect(!swipe(.Left, to: .init(x: -48, y: 0)))
        #expect(!swipe(.Left, to: .init(x: -100, y: 90)))
        #expect(!swipe(.Up, to: .init(x: -90, y: -100)))
    }

    @Test func theSwipeThatReachesTheLastPageLeavesItOpen() {
        #expect(!swipe(nil, to: .init(x: -200, y: 0), ends: .Left))
        #expect(!swipe(.Left, to: .init(x: -200, y: 0), ends: nil))
    }

    @Test func aFingerThatRestsFirstIsSelectingText() {
        #expect(!swipe(.Left, to: .init(x: -200, y: 0), after: 600))
    }

    @Test func aSecondFingerOrACancelledTouchDoesNotFinish() {
        let gesture = EpubEndSwipeGesture()
        let onward: () -> EpubEndSwipe? = { .Left }
        _ = gesture.receive([finger(500, at: 0)], onward: onward)
        _ = gesture.receive([finger(480, at: 20), finger(300, at: 20, id: 1)], onward: onward)
        #expect(!gesture.receive([finger(300, at: 60, pressed: false)], onward: onward))
        _ = gesture.receive([finger(500, at: 100)], onward: onward)
        gesture.cancel()
        #expect(!gesture.receive([finger(300, at: 160, pressed: false)], onward: onward))
    }

    @Test func aSwipePastTheLastPageFinishesOnceTheBookIsThere() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        drag(h.screen, by: -200)
        #expect(!h.completionRequested)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true))
        drag(h.screen, by: 200)
        h.screen.selection.selectionChanged()
        drag(h.screen, by: -200)
        #expect(!h.completionRequested)
        h.screen.selection.selectionCleared()
        drag(h.screen, by: -200)
        #expect(h.completionRequested)
    }

    @Test func aSwipeAtANoteOpenedFromTheTextDoesNotFinish() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true))
        drag(h.screen, by: -200)
        #expect(!h.completionRequested)
        #expect(h.screen.noteReturnLabel == "Back to page 1")
        #expect(h.store.writes.withLock { $0.isEmpty })
        try await h.screen.returnFromNote()
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true))
        drag(h.screen, by: -200)
        #expect(h.completionRequested)
    }

    private func drag(_ screen: EpubReaderScreenState, by x: Float) {
        screen.touched([finger(300, at: 0)])
        screen.touched([finger(300 + x / 2, at: 40)])
        screen.touched([finger(300 + x, at: 80, pressed: false)])
    }
    private func swipe(_ onward: EpubEndSwipe?, to drag: ReaderOffset, after rest: Int64 = 0) -> Bool {
        swipe(onward, to: drag, ends: onward, after: rest)
    }
    private func swipe(_ onward: EpubEndSwipe?, to drag: ReaderOffset, ends: EpubEndSwipe?, after rest: Int64 = 0) -> Bool {
        let gesture = EpubEndSwipeGesture()
        func sample(_ part: Float, _ time: Int64, _ pressed: Bool) -> ReaderPointerSample {
            .init(id: 0, position: .init(x: 500 + drag.x * part, y: 500 + drag.y * part), pressed: pressed, timeMillis: rest + time)
        }
        _ = gesture.receive([.init(id: 0, position: .init(x: 500, y: 500), pressed: true, timeMillis: 0)], onward: { onward })
        _ = gesture.receive([sample(0.5, 40, true)], onward: { onward })
        return gesture.receive([sample(1, 80, false)], onward: { ends })
    }
    private func finger(_ x: Float, at time: Int64, id: Int = 0, pressed: Bool = true) -> ReaderPointerSample {
        .init(id: id, position: .init(x: x, y: 400), pressed: pressed, timeMillis: time)
    }
}
