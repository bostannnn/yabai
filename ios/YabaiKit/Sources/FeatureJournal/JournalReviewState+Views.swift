import CoreModel
import Observation

public struct JournalReviewSavedState: Codable, Hashable, Sendable {
  public var selectedRating: Int?
  public var reviewText: String
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.selectedRating == rhs.selectedRating && textKey(lhs.reviewText) == textKey(rhs.reviewText)
  }
  public func hash(into hasher: inout Hasher) { hasher.combine(selectedRating); hasher.combine(textKey(reviewText)) }
  public init(selectedRating: Int?, reviewText: String) { self.selectedRating = selectedRating; self.reviewText = reviewText }
}
extension JournalReviewState {
  public var saved: JournalReviewSavedState { .init(selectedRating: selectedRating, reviewText: reviewText) }
  public convenience init(saved: JournalReviewSavedState) { self.init(initialRating: saved.selectedRating, initialReviewText: saved.reviewText) }
}
/// A different book starts a new draft. Updates to this book keep unsaved edits.
@MainActor @Observable public final class JournalReviewOwner {
  public private(set) var itemId: String
  public private(set) var initialRating: Int?
  public private(set) var initialReviewText: String
  public private(set) var state: JournalReviewState
  private var submitted: JournalReviewSavedState?
  public init(itemId: String, initialRating: Int?, initialReviewText: String, saved: JournalReviewSavedState? = nil) {
    self.itemId = itemId; self.initialRating = initialRating; self.initialReviewText = initialReviewText
    state = saved.map(JournalReviewState.init(saved:)) ?? JournalReviewState(initialRating: initialRating, initialReviewText: initialReviewText)
  }
  func markSubmitted() { submitted = state.saved }
  public func update(itemId: String, initialRating: Int?, initialReviewText: String) {
    guard textKey(self.itemId) != textKey(itemId) || self.initialRating != initialRating || textKey(self.initialReviewText) != textKey(initialReviewText) else { return }
    if textKey(self.itemId) == textKey(itemId), submitted != state.saved {
      state.mergeSnapshot(previousRating: self.initialRating, previousText: self.initialReviewText,
                          rating: initialRating, text: initialReviewText)
    } else {
      state = JournalReviewState(initialRating: initialRating, initialReviewText: initialReviewText)
    }
    submitted = nil
    self.itemId = itemId; self.initialRating = initialRating; self.initialReviewText = initialReviewText
  }
}
