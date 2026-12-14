import FeatureReaderCore
import Testing
@testable import FeatureReaderComics

@MainActor struct ComicsReaderGestureModifierTest {
  @Test func singleFingerSwipeMovesPagerPage() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    #expect(h.pager.currentPage == 0)
    h.swipe(); try await comicFrames(h.clock) { h.pager.settledPage == 1 }
    #expect(h.pager.currentPage == 1)
    h.swipe(from: 30, to: 270, time: 1000); try await comicFrames(h.clock) { h.pager.settledPage == 0 }
    #expect(h.pager.currentPage == 0)
  }
  @Test func centerTapTogglesOverlayState() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    #expect(!h.overlayVisible)
    try await h.tap(150); #expect(h.overlayVisible)
    try await h.tap(150, time: 600); #expect(!h.overlayVisible)
  }
  @Test func hiddenOverlayEdgeTapsNavigateInLtr() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    #expect(!h.overlayVisible && h.navigation == 0)
    try await h.tap(30); #expect(h.navigation == -1 && !h.overlayVisible)
    try await h.tap(270, time: 600); #expect(h.navigation == 0 && !h.overlayVisible)
  }
  @Test func visibleOverlayEdgeTapsNavigateInLtr() async throws {
    let h = try ComicGestureHarness(overlay: true); defer { h.stop() }
    #expect(h.overlayVisible && h.navigation == 0)
    try await h.tap(270); #expect(h.navigation == 1 && h.overlayVisible)
    try await h.tap(30, time: 600); #expect(h.navigation == 0 && h.overlayVisible)
  }
  @Test func edgeTapsMirrorNavigationInRtl() async throws {
    let h = try ComicGestureHarness(direction: .rtl); defer { h.stop() }
    try await h.tap(30); #expect(h.navigation == 1)
    try await h.tap(270, time: 600); #expect(h.navigation == 0)
  }
  @Test func edgeTapsUseUpdatedReadingDirection() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    try await h.tap(30); #expect(h.navigation == -1)
    h.configure(.rtl)
    try await h.tap(30, time: 600); #expect(h.navigation == 0)
    try await h.tap(270, time: 1200); #expect(h.navigation == -1)
  }
  @Test func twoFingerGestureActivatesZoomState() {
    let h = try! ComicGestureHarness(); defer { h.stop() }
    #expect(!h.viewport.isZoomed)
    h.touch.receive([comicPointer(0)])
    h.touch.receive([comicPointer(0, time: 10), comicPointer(300, id: 1, time: 10)])
    h.touch.receive([comicPointer(-80, time: 30), comicPointer(380, id: 1, time: 30)])
    h.touch.receive([comicPointer(-80, pressed: false, time: 40), comicPointer(380, id: 1, time: 40)])
    h.touch.receive([comicPointer(380, id: 1, pressed: false, time: 50)])
    #expect(h.viewport.isZoomed)
  }
  @Test func doubleTapZoomsTowardTappedSide() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    try await h.doubleTap(0)
    #expect(h.viewport.isZoomed && h.viewport.offset.x > 1)
  }
  @Test func zoomedPanAtPreviousEdgeDoesNotMovePager() async throws {
    let h = try ComicGestureHarness(page: 1); defer { h.stop() }
    try await h.doubleTap(0)
    h.swipe(from: 30, to: 270, time: 1000)
    #expect(h.pager.currentPage == 1 && !h.pager.isDragging)
  }
  @Test func zoomedPanAtNextEdgeDoesNotMovePager() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    try await h.doubleTap(300)
    h.swipe(time: 1000)
    #expect(h.pager.currentPage == 0 && !h.pager.isDragging)
  }
  @Test func zoomedEdgeTapsDoNotNavigatePages() async throws {
    let h = try ComicGestureHarness(); defer { h.stop() }
    try await h.doubleTap(0)
    #expect(h.viewport.isZoomed && h.navigation == 0)
    try await h.tap(270, time: 1000); #expect(h.navigation == 0)
    try await h.tap(30, time: 1600); #expect(h.navigation == 0)
  }
}
