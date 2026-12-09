import Testing
@testable import YabaiUI

struct AppTopBarCentredRowTest {
    @Test func `a wide bar centres the field on the bar whatever the ends hold`() {
        let placement = appTopBarCentredPlacement(barWidth: 1128, leadingWidth: 0, trailingWidth: 96, maxCentreWidth: 640, gap: 4)
        #expect(placement.width == 640); #expect(placement.x == (1128 - 640) / 2)
    }
    @Test func `a field that would reach the buttons slides toward the roomier side`() {
        let placement = appTopBarCentredPlacement(barWidth: 800, leadingWidth: 48, trailingWidth: 96, maxCentreWidth: 640, gap: 4)
        #expect(placement.width == 640); #expect(placement.x == 800 - 96 - 4 - 640)
    }
    @Test func `a narrow bar fills the room between the buttons`() {
        let placement = appTopBarCentredPlacement(barWidth: 380, leadingWidth: 48, trailingWidth: 96, maxCentreWidth: 640, gap: 4)
        #expect(placement.x == 52); #expect(placement.width == 380 - 96 - 4 - 52)
    }
}
