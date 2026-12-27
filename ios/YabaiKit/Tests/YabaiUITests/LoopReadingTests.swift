import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopReadingTests {
    @Test func pressedJacketsSettleOnTheSameSurface() {
        let home = LoopJacketDepth.lift(featured: true, pressed: false)
        let shelf = LoopJacketDepth.lift(featured: false, pressed: false)
        let contact = LoopJacketDepth.lift(featured: true, pressed: true)
        #expect(home > shelf)
        #expect(shelf > contact)
        #expect(contact == LoopJacketDepth.lift(featured: false, pressed: true))
    }

    @Test func landscapeAndAccessibility() {
        #expect(LoopReadingLayout.paneWidth(.init(width: 390, height: 844), largeType: false) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 750, height: 300), largeType: false) == 320)
        #expect(LoopReadingLayout.paneWidth(.init(width: 750, height: 300), largeType: true) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1350, height: 800), largeType: false) == 420)
    }
    @Test func largeTextLeavesRoomForTheCatalog() {
        #expect(LoopReadingLayout.paneWidth(.init(width: 1059, height: 834), largeType: true) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1060, height: 834), largeType: true) == 480)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1210, height: 834), largeType: true) == 480)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1100, height: 1400), largeType: true) == nil)
    }
}
