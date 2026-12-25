import Foundation
import Testing
import YabaiUI

@testable import FeatureJournal

struct JournalRatingEditorTest {
  @Test("a finger that moves up or down scrolls and only a sideways one rates")
  func firstDirectionPastSlopWins() {
    func first(_ x: CGFloat, _ y: CGFloat) -> AppScrubDirection {
      AppScrubDirection.undecided.after(from: .zero, to: CGPoint(x: x, y: y), touchSlop: 10)
    }
    #expect(first(6, 8) == .undecided)
    #expect(first(-11, 3) == .horizontal)
    #expect(first(3, 11) == .vertical)
    #expect(first(12, -12) == .vertical)
    #expect(first(-11, 3).after(from: .zero, to: CGPoint(x: 0, y: 90), touchSlop: 10) == .horizontal)
    #expect(first(3, 11).after(from: .zero, to: CGPoint(x: 90, y: 0), touchSlop: 10) == .vertical)
  }

  @Test("rating labels use five star half steps") func test0() throws {
    #expect(journalRatingLabel(nil) == "No rating")
    for (rating, label) in [
      (1, "Rated 0.5"), (2, "Rated 1.0"), (7, "Rated 3.5"), (10, "Rated 5.0"),
    ] { #expect(journalRatingLabel(rating) == label) }
  }
  @Test("rating labels clamp to supported range") func test1() throws {
    #expect(journalRatingLabel(-1) == "Rated 0.5")
    #expect(journalRatingLabel(12) == "Rated 5.0")
  }
  @Test("star row offset maps half steps inside star slots") func test2() throws {
    for (offset, rating): (Float, Int) in [
      (0, 1), (19.9, 1), (20, 2), (48, 3), (193, 9), (212, 10),
    ] { #expect(mappedRating(offset) == rating) }
  }
  @Test("star row offset resolves gutters to nearest star slot") func test3() throws {
    for (offset, rating): (Float, Int) in [(41, 2), (43.9, 2), (44, 3), (47, 3), (48, 3)] {
      #expect(mappedRating(offset) == rating)
    }
  }
  @Test("star row offset clamps outside rating slots") func test4() throws {
    #expect(mappedRating(-20) == 1)
    #expect(mappedRating(252) == 10)
    #expect(mappedRating(10, slot: 0) == nil)
    #expect(mappedRating(10, gap: -1) == nil)
    #expect(mappedRating(10, count: 0) == nil)
  }
  @Test("rating star slots use full size when row has enough width") func test5() throws {
    #expect(ratingStarSlotSizeFor(320) == 46)
    #expect(ratingStarSlotSizeFor(258) == 46)
  }
  @Test("rating star slots shrink when the row is narrow") func test6() throws {
    #expect(abs(ratingStarSlotSizeFor(244) - 44) < 0.001)
    #expect(abs(ratingStarSlotSizeFor(150) - 25.2) < 0.001)
  }
  @Test("rating release clears only when a tap repeats the selected value") func test7() throws {
    #expect(
      ratingSelectionForRelease(selectedRating: 9, resolvedRating: 9, movedPastTouchSlop: false)
        == nil)
    #expect(
      ratingSelectionForRelease(selectedRating: 9, resolvedRating: 9, movedPastTouchSlop: true) == 9
    )
    #expect(
      ratingSelectionForRelease(selectedRating: 9, resolvedRating: 8, movedPastTouchSlop: false)
        == 8)
  }
  @Test("the Finished screen's hint says what a tap does, then the pick, then the rating")
  func test8() throws {
    #expect(journalFinishedRatingHint(selectedRating: nil, previewRating: nil) == "Tap to rate")
    #expect(journalFinishedRatingHint(selectedRating: nil, previewRating: 7) == "3.5")
    #expect(journalFinishedRatingHint(selectedRating: 7, previewRating: 8) == "4.0")
    #expect(journalFinishedRatingHint(selectedRating: 7, previewRating: nil) == "Rated 3.5")
  }
  @Test("the Finished stars keep 52 dp slots and spread across the card's column") func test9()
    throws
  {
    #expect(finishedStarSlotSizeFor(360) == 52)
    #expect(finishedStarSpreadGap(360, 52) == 25)
    #expect(finishedStarSlotSizeFor(256) == 48)
    #expect(finishedStarSpreadGap(256, 48) == 4)
  }
}
private func mappedRating(_ x: Float, slot: Float = 40, gap: Float = 8, count: Int = 5) -> Int? {
  ratingFromStarRowOffset(offsetX: x, starSlotWidth: slot, starGapWidth: gap, starCount: count)
}
