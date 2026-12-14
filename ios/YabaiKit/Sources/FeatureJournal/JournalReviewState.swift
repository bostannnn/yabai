import CoreModel
import Observation

@MainActor @Observable public final class JournalReviewState {
  public var selectedRating: Int?
  public var reviewText: String
  public init(initialRating: Int?, initialReviewText: String) {
    selectedRating = initialRating
    reviewText = initialReviewText
  }
}
public func shouldSaveJournalReview(
  initialRating: Int?, initialReviewText: String, rating: Int?, reviewText: String
) -> Bool {
  initialRating != nil || nonblank(initialReviewText) != nil || rating != nil
    || nonblank(reviewText) != nil
}
