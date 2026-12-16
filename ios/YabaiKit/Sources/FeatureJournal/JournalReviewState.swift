import CoreModel
import Observation

@MainActor @Observable public final class JournalReviewState {
  public var selectedRating: Int?
  public var reviewText: String
  public init(initialRating: Int?, initialReviewText: String) {
    selectedRating = initialRating
    reviewText = initialReviewText
  }

  // Rating saves can arrive after the next keystroke. Refresh only untouched fields.
  func mergeSnapshot(previousRating: Int?, previousText: String, rating: Int?, text: String) {
    if selectedRating == previousRating { selectedRating = rating }
    if textKey(reviewText) == textKey(previousText) { reviewText = text }
  }
}

func journalReviewHint(_ source: SourceType) -> String? {
  source.profile.localJournalWriteSyncState == .DIRTY ? "Connected services can sync reviews." : nil
}
public func shouldSaveJournalReview(
  initialRating: Int?, initialReviewText: String, rating: Int?, reviewText: String
) -> Bool {
  initialRating != nil || nonblank(initialReviewText) != nil || rating != nil
    || nonblank(reviewText) != nil
}
