import Foundation
import Testing
import YabaiUI

struct AppFolderDrawerMetricsTest {
  let drawer = AppFolderDrawerMetrics(pitch: 112, edge: 8)

  @Test func atRestTheFoldersLie112ApartAndNothingIsCovered() {
    for index in 0..<9 {
      #expect(drawer.top(index: index, scrolled: 0, count: 9) == CGFloat(index * 112))
      #expect(drawer.depth(index: index, scrolled: 0, count: 9) == 0)
    }
  }

  @Test func pullingDownPastTheTopKeepsTheFoldersTogether() {
    #expect(drawer.top(index: 0, scrolled: -30, count: 9) == 30)
    #expect(drawer.top(index: 1, scrolled: -30, count: 9) == 142)
  }

  @Test func theFirstFoldersMoveAsInThePrototype() {
    for s in stride(from: 0, through: 416, by: 13) {
      let at = (0...8).map { CGFloat(max($0 * 112 - s, $0 * 8)) }
      for k in 0...4 {
        #expect(abs(at[k] - drawer.top(index: k, scrolled: CGFloat(s), count: 9)) < 0.01)
      }
      var covered: CGFloat = 0
      for (here, next) in zip(at, at.dropFirst()) { covered += min(1, max(0, 1 - (next - here - 8) / 104)) }
      #expect(abs(covered - drawer.depth(index: 0, scrolled: CGFloat(s), count: 9)) < 0.01)
    }
  }

  @Test func fourEdgesShowAboveTheFolderInFront() {
    for i in [4, 5, 40, 400] {
      let s = drawer.scrolledTo(index: i)
      #expect(abs(drawer.reached(scrolled: s, count: 1000) - CGFloat(i)) < 0.01)
      #expect(abs(drawer.top(index: i, scrolled: s, count: 1000) - 32) < 0.1)
      #expect(abs(drawer.top(index: i - 4, scrolled: s, count: 1000)) < 0.1)
      #expect(drawer.depth(index: i - 5, scrolled: s, count: 1000) > AppFolderDrawerMetrics.hidden)
    }
  }

  @Test func noFolderJumpsWhicheverWayItIsScrolled() {
    for i in 0..<12 {
      var before = drawer.top(index: i, scrolled: 0, count: 12)
      for s in 1...1600 {
        let now = drawer.top(index: i, scrolled: CGFloat(s), count: 12)
        #expect((-0.01...1.01).contains(before - now))
        before = now
      }
    }
  }

  @Test func thePileLeavesWithItsLastFolder() {
    let end = drawer.scrolledTo(index: 2)
    #expect(drawer.top(index: 2, scrolled: end, count: 3) == 16)
    #expect(drawer.top(index: 2, scrolled: end + 100, count: 3) == -84)
    #expect(drawer.top(index: 1, scrolled: end + 100, count: 3) == -92)
    #expect(drawer.depth(index: 2, scrolled: end + 100, count: 3) == 0)
  }

  @Test func aCoveredFolderIsSmallerAndDarkerUpToALimit() {
    #expect(AppFolderDrawerMetrics.scale(depth: 0) == 1)
    #expect(abs(AppFolderDrawerMetrics.scale(depth: 1) - 0.966) < 0.0001)
    #expect(abs(AppFolderDrawerMetrics.scale(depth: 9) - 0.83) < 0.0001)
    #expect(abs(AppFolderDrawerMetrics.dim(depth: 1) - 0.2) < 0.0001)
    #expect(AppFolderDrawerMetrics.dim(depth: 4) == 0.62)
  }

  @Test func thousandFolderSweepIncludesEveryVisibleFolder() {
    let viewport: CGFloat = 730
    for s in -740...112100 {
      let scroll = CGFloat(s)
      let range = drawer.range(scrolled: scroll, viewport: viewport, count: 1000, height: 196)
      // Depth decreases monotonically and top increases monotonically. Check
      // both neighbours as well as every potentially visible slot.
      let front = Int(drawer.reached(scrolled: scroll, count: 1000))
      if range.count > Int(viewport / drawer.pitch) + 10 || (!range.isEmpty && front - range.lowerBound > 6) {
        Issue.record("Oversized window at \(s)")
        return
      }
      for i in max(0, front - 6)..<min(1000, front + 11) {
        let y = drawer.top(index: i, scrolled: scroll, count: 1000)
        if y < viewport && y + 196 > 0 && drawer.depth(index: i, scrolled: scroll, count: 1000) <= AppFolderDrawerMetrics.hidden,
           !range.contains(i) {
          Issue.record("Missing \(i) at \(s)")
          return
        }
      }
    }
  }
}
