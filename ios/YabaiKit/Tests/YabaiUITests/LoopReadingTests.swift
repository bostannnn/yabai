import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopReadingTests {
    @Test func landscapeAndAccessibility() {
        #expect(LoopReadingLayout.paneWidth(.init(width: 390, height: 844), largeType: false) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 750, height: 300), largeType: false) == 320)
        #expect(LoopReadingLayout.paneWidth(.init(width: 750, height: 300), largeType: true) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1350, height: 800), largeType: false) == 420)
    }
    @Test func ambientOnlyWhenVisibleAndAllowed() {
        for mask in 0..<16 {
            let active = LoopAmbientField.canAnimate(visible: mask & 1 != 0, active: mask & 2 != 0,
                                                     reduced: mask & 4 != 0, contrast: mask & 8 != 0)
            #expect(active == (mask == 3))
        }
    }
}
