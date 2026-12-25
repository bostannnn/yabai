import CoreModel
import Foundation
import YabaiUI

public let MaxRating = 10
public let MaxStars = 5
public let RatingStarSlotSize: CGFloat = 46
public let RatingStarGap: CGFloat = 6
public let FinishedStarSlotSize: CGFloat = 52
public let FinishedStarGap: CGFloat = 4
public let StarEntranceDelayMillis: Int64 = 220
public let StarEntranceStaggerMillis: Int64 = 50
public let StarEntranceScale: Float = 0.6
public let JournalRatingStarsTag = "journal-rating-stars"
public enum JournalRatingLayout: Hashable, Sendable { case Centered, Spread, Stacked }
public func finishedStarSlotSizeFor(_ maxWidth: CGFloat) -> CGFloat {
  max(0, min(52, (maxWidth - 16) / 5))
}
public func finishedStarSpreadGap(_ maxWidth: CGFloat, _ slot: CGFloat) -> CGFloat {
  max(4, (maxWidth - slot * 5) / 4)
}
public func ratingStarSlotSizeFor(_ maxWidth: CGFloat) -> CGFloat {
  max(0, min(46, max(0, max(0, maxWidth) - 24) / 5))
}
public func ratingStarRowWidth(starSlotSize: CGFloat, starGap: CGFloat) -> CGFloat {
  starSlotSize * 5 + starGap * 4
}
public func journalFinishedRatingHint(selectedRating: Int?, previewRating: Int?) -> String {
  if let previewRating { return journalRatingValueLabel(previewRating) }
  return selectedRating.map { "Rated " + journalRatingValueLabel($0) } ?? "Tap to rate"
}
public func journalRatingLabel(_ rating: Int?) -> String {
  rating.map { "Rated " + journalRatingValueLabel($0) } ?? "No rating"
}
public func journalRatingFeedbackLabel(selectedRating: Int?, previewRating: Int?) -> String {
  previewRating.map { "Selecting " + journalRatingValueLabel($0) }
    ?? journalRatingLabel(selectedRating)
}
public func journalRatingValueLabel(_ rating: Int) -> String {
  javaFixedDecimal(Double(clamped(rating, 1, 10)) / 2, digits: 1)
}
public func journalRatingContentDescription(displayedRating: Int?, selectedRating: Int?) -> String {
  "Rating, " + journalRatingLabel(displayedRating)
    + (selectedRating != nil && displayedRating == selectedRating ? ". Tap again to clear" : "")
}
public func journalRatingAccessibilityActions(selectedRating: Int?) -> [(
  label: String, rating: Int?
)] {
  var result: [(label: String, rating: Int?)] = (1...10).map {
    ("Rate \(journalRatingValueLabel($0)) stars", $0)
  }
  if selectedRating != nil { result.append(("Clear rating", nil)) }
  return result
}
public func ratingSelectionForRelease(
  selectedRating: Int?, resolvedRating: Int, movedPastTouchSlop: Bool
) -> Int? {
  !movedPastTouchSlop && selectedRating == resolvedRating ? nil : resolvedRating
}
public func ratingFromStarRowOffset(
  offsetX: Float, starSlotWidth: Float, starGapWidth: Float, starCount: Int = MaxStars
) -> Int? {
  if starSlotWidth <= 0 || starGapWidth < 0 || starCount <= 0 { return nil }
  let totalWidth = starSlotWidth * Float(starCount) + starGapWidth * Float(starCount - 1)
  let offset = clamped(offsetX, 0, totalWidth)
  let pitch = starSlotWidth + starGapWidth
  let index = clamped(
    kotlinInt(Double(floor((offset + starGapWidth / 2) / pitch))), 0, starCount - 1)
  let within = clamped(offset - Float(index) * pitch, 0, starSlotWidth)
  return clamped(index * 2 + (within < starSlotWidth / 2 ? 1 : 2), 1, starCount * 2)
}
extension CGPoint {
  public func isPastTouchSlopFrom(origin: CGPoint, touchSlop: CGFloat) -> Bool {
    hypot(x - origin.x, y - origin.y) > touchSlop
  }
}

extension AppScrubDirection {
  /// As in RatingDrag.after, a tie belongs to the page and a turn cannot reclaim a scroll.
  func after(from origin: CGPoint, to point: CGPoint, touchSlop: CGFloat) -> Self {
    guard self == .undecided, point.isPastTouchSlopFrom(origin: origin, touchSlop: touchSlop) else { return self }
    return abs(point.x - origin.x) > abs(point.y - origin.y) ? .horizontal : .vertical
  }
}
