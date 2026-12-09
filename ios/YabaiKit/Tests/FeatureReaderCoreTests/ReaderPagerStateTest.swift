import Foundation
import Synchronization
import Testing
@testable import FeatureReaderCore

@MainActor struct ReaderPagerStateTest {
  @Test("Added: shared pager settles back below halfway and forward above halfway")
  func addedSettle() async throws {
    let pager = ReaderPagerState(pageCount: 5, initialPage: 2, width: 300, clock: PagerFastClock())
    #expect(pager.beginDrag()); pager.drag(by: -149)
    #expect(pager.visiblePages == [2, 3])
    try await pager.release(velocity: 0); #expect(pager.settledPage == 2)
    #expect(pager.beginDrag()); pager.drag(by: -151)
    try await pager.release(velocity: 0); #expect(pager.settledPage == 3)
  }
  @Test("Added: shared pager flings at most one page even after a huge drag")
  func addedOnePage() async throws {
    let pager = ReaderPagerState(pageCount: 8, initialPage: 2, width: 300, clock: PagerFastClock())
    #expect(pager.beginDrag()); pager.drag(by: -10)
    try await pager.release(velocity: -401); #expect(pager.settledPage == 3)
    #expect(pager.beginDrag()); pager.drag(by: -1200)
    #expect(pager.visiblePages.count <= 2 && pager.position == 4)
    try await pager.release(velocity: -10000); #expect(pager.settledPage == 4)
  }
  @Test("Added: shared pager reverses physical translation for RTL")
  func addedRTL() async throws {
    let pager = ReaderPagerState(pageCount: 3, width: 300, rightToLeft: true, clock: PagerFastClock())
    #expect(pager.beginDrag()); pager.drag(by: 151)
    #expect(pager.translation(for: 1) < 0)
    try await pager.release(velocity: 0); #expect(pager.settledPage == 1)
  }
  @Test("Added: shared touch source left-edge cancellation leaves the pager on its settled page")
  func addedEdgeCancellation() {
    let pager = ReaderPagerState(pageCount: 3, initialPage: 1, width: 300, clock: PagerFastClock())
    let source = ReaderTouchSource(onSamples: { _ in false }, onCancel: { pager.cancelDrag() })
    #expect(pager.beginDrag()); pager.drag(by: 140)
    // Native ReaderTouchSource calls this when its physical-window edge drag crosses slop.
    source.onCancel()
    #expect(pager.position == 1 && pager.settledPage == 1 && !pager.isDragging)
    pager.userScrollEnabled = false; #expect(!pager.beginDrag())
  }
}
private final class PagerFastClock: ReaderFrameClock {
  let value = Mutex<Int64>(0)
  func nextFrameNanos() async throws -> Int64 {
    try Task.checkCancellation(); await Task.yield()
    return value.withLock { $0 += 16_666_667; return $0 }
  }
}
