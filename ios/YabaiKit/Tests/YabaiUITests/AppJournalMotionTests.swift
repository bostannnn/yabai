import Testing
@testable import YabaiUI

struct AppJournalMotionTests {
  @Test func individualBarsSettleAtTheirTrueHeight() {
    #expect(abs(JournalBarMotion.rise(0, 0) - 0.04) < 0.0001)
    #expect(JournalBarMotion.rise(0.25, 0) > JournalBarMotion.rise(0.25, 23))
    for index in 0..<24 {
      #expect(JournalBarMotion.rise(1, index) == 1)
      #expect(JournalBarMotion.rise(10, index) == 1)
    }
  }

  @Test func highlightsMoveRightAndLeaveAQuietInterval() {
    #expect(JournalBarMotion.shimmer(0.14, 0) > 0.29)
    #expect(JournalBarMotion.shimmer(0.14, 23) == 0)
    #expect(JournalBarMotion.shimmer(0.14 + 23 * 0.095, 23) > 0.29)
    for index in 0..<24 {
      #expect(JournalBarMotion.shimmer(5, index) == 0)
      let difference = JournalBarMotion.shimmer(8.7, index) - JournalBarMotion.shimmer(0.7, index)
      #expect(abs(difference) < 0.0001)
    }
  }
}
