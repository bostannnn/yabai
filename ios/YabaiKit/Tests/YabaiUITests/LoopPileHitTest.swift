import Foundation
import Testing
@testable import YabaiUI

@MainActor struct LoopPileHitTest {
  @Test func aPullOrASwipeOnTheFrontBookIsNeverATap() {
    let touch = PileTap()
    let down = CGPoint(x: 90, y: 120)
    for end in [CGPoint(x: 90, y: 180), CGPoint(x: 30, y: 120), CGPoint(x: 100, y: 120)] {
      touch.begin(down)
      touch.sample(end)
      #expect(!touch.stayed)
      touch.sample(down)
      #expect(!touch.stayed)
    }
    touch.begin(down)
    touch.sample(CGPoint(x: 92, y: 123))
    #expect(touch.stayed)
  }
}
