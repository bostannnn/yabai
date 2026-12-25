import CoreModel
import Observation

@MainActor @Observable public final class JournalReviewState {
  let itemId: String?
  private var rating: Int?
  private var text: String
  private(set) var editedRating = false
  private(set) var editedText = false
  public var selectedRating: Int? {
    get { rating }
    set { editedRating = true; rating = newValue }
  }
  public var reviewText: String {
    get { text }
    set { editedText = true; text = newValue }
  }
  public init(initialRating: Int?, initialReviewText: String, itemId: String? = nil) {
    self.itemId = itemId
    rating = initialRating
    text = initialReviewText
  }

  // Even a matching echo can be followed by an older one. Edits belong to the book
  // for the lifetime of the draft, including a deliberate clear back to nil or "".
  func applySnapshot(rating: Int?, text: String) {
    if !editedRating { self.rating = rating }
    if !editedText { self.text = text }
  }

  func restoreEdits(_ saved: JournalReviewSavedState) {
    if saved.editedRating == true { selectedRating = saved.selectedRating }
    if saved.editedText == true { reviewText = saved.reviewText }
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
