import CoreGraphics
import Testing
@testable import YabaiUI

struct AppCardPileMetricsTests {
  private let mixed = AppCardPileMetrics(heights: [300, 420, 160, 380, 240, 300, 200], spacing: 14, viewport: 700, edge: 8)

  @Test func equalCardsLieLikeTheFoldersOnLists() {
    let folders = AppFolderDrawerMetrics(pitch: 112, edge: 8)
    let cards = AppCardPileMetrics(heights: Array(repeating: 98, count: 9), spacing: 14, viewport: 700, edge: 8)
    for scrolled in stride(from: CGFloat(-40), through: 1200, by: 7) {
      for index in 0..<9 {
        #expect(abs(cards.top(index: index, scrolled: scrolled) - folders.top(index: index, scrolled: scrolled, count: 9)) < 0.001)
        #expect(abs(cards.depth(index: index, scrolled: scrolled) - folders.depth(index: index, scrolled: scrolled, count: 9)) < 0.001)
      }
    }
  }

  @Test func aCardScrollsWithTheFingerUntilItLiesOnThePile() {
    for index in 1..<mixed.tops.count {
      let rest = mixed.scrolledTo(index: index)
      #expect(abs(mixed.top(index: index, scrolled: rest - 30) - mixed.top(index: index, scrolled: rest) - 30) < 0.001)
      #expect(abs(mixed.top(index: index, scrolled: rest) - 8 * CGFloat(min(index, 4))) < 0.001)
      #expect(mixed.depth(index: index, scrolled: rest) == 0 && mixed.depth(index: index - 1, scrolled: rest) == 1)
    }
  }

  @Test func nothingJumpsOnTheWay() {
    let end = mixed.scrolledTo(index: 6) + 200
    for index in mixed.tops.indices {
      var before = mixed.top(index: index, scrolled: -20)
      for scrolled in stride(from: CGFloat(-19), through: end, by: 1) {
        let now = mixed.top(index: index, scrolled: scrolled)
        #expect(now <= before + 0.001 && before - now <= 1.001)
        before = now
      }
    }
  }

  @Test func fourEdgesStayAndTheFifthCardIsGone() {
    let rest = mixed.scrolledTo(index: 6)
    #expect((2...6).map { mixed.top(index: $0, scrolled: rest) } == [0, 8, 16, 24, 32])
    #expect(mixed.depth(index: 1, scrolled: rest) > AppFolderDrawerMetrics.hidden)
  }

  @Test func aCardHigherThanTheScreenShowsItsEndBeforeItStops() {
    let pile = AppCardPileMetrics(heights: [300, 1000, 300], spacing: 14, viewport: 700, edge: 8)
    let rest = pile.scrolledTo(index: 1)
    #expect(pile.top(index: 1, scrolled: rest) + 1000 == 700)
    // It stays there while the next one comes over it.
    #expect(pile.top(index: 1, scrolled: rest + 100) == pile.top(index: 1, scrolled: rest))
  }

  @Test func thePageEndsWithTheLastCardOnTopOfItsPile() {
    let year = AppCardPileMetrics(heights: [900, 300, 260], spacing: 14, viewport: 600, edge: 8)
    for (pile, height) in [(mixed, CGFloat(2000 + 6 * 14)), (year, 1460 + 2 * 14)] {
      let last = pile.tops.count - 1
      for below in [CGFloat(0), 24] {
        let viewport: CGFloat = last == 6 ? 700 : 600
        let end = height + pile.room(below: below) + below - viewport
        #expect(end == pile.scrolledTo(index: last))
        #expect(pile.top(index: last, scrolled: end) == 8 * CGFloat(min(last, 4)))
        #expect(pile.depth(index: last - 1, scrolled: end) == 1)
      }
    }
    // A last card as high as the screen needs no room, and one card alone never piles.
    #expect(AppCardPileMetrics(heights: [300, 900], spacing: 14, viewport: 600, edge: 8).room(below: 24) == 0)
    #expect(AppCardPileMetrics(heights: [300], spacing: 14, viewport: 600, edge: 8).room() == 0)
  }

  @Test func aShorterCardKnowsHowMuchWouldHangOutBelowIt() {
    #expect(mixed.hangs == [0, 0, 260, 40, 180, 120, 220])
  }
}
