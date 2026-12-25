import CoreModel
import Observation

public struct JournalReviewSavedState: Codable, Hashable, Sendable {
  // Legacy Finished payloads have neither an item key nor edit flags.
  var itemId: String?
  var editedRating: Bool?
  var editedText: Bool?
  public var selectedRating: Int?
  public var reviewText: String
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.itemId.map(textKey) == rhs.itemId.map(textKey)
      && lhs.editedRating == rhs.editedRating && lhs.editedText == rhs.editedText
      && lhs.selectedRating == rhs.selectedRating && textKey(lhs.reviewText) == textKey(rhs.reviewText)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(itemId.map(textKey))
    hasher.combine(editedRating)
    hasher.combine(editedText)
    hasher.combine(selectedRating)
    hasher.combine(textKey(reviewText))
  }
  public init(selectedRating: Int?, reviewText: String) { self.selectedRating = selectedRating; self.reviewText = reviewText }
}
extension JournalReviewState {
  public var saved: JournalReviewSavedState {
    var value = JournalReviewSavedState(selectedRating: selectedRating, reviewText: reviewText)
    value.itemId = itemId
    value.editedRating = editedRating
    value.editedText = editedText
    return value
  }
  public convenience init(saved: JournalReviewSavedState) {
    self.init(initialRating: saved.selectedRating, initialReviewText: saved.reviewText, itemId: saved.itemId)
    restoreEdits(saved)
  }
}
/// A different book starts a new draft. Updates to this book keep unsaved edits.
@MainActor @Observable public final class JournalReviewOwner {
  public private(set) var itemId: String
  public private(set) var initialRating: Int?
  public private(set) var initialReviewText: String
  public private(set) var state: JournalReviewState
  public init(itemId: String, initialRating: Int?, initialReviewText: String, saved: JournalReviewSavedState? = nil) {
    self.itemId = itemId; self.initialRating = initialRating; self.initialReviewText = initialReviewText
    state = JournalReviewState(initialRating: initialRating, initialReviewText: initialReviewText, itemId: itemId)
    if let saved, let id = saved.itemId, textEquals(id, itemId) { state.restoreEdits(saved) }
  }
  public func update(itemId: String, initialRating: Int?, initialReviewText: String) {
    if textEquals(self.itemId, itemId) {
      state.applySnapshot(rating: initialRating, text: initialReviewText)
    } else {
      state = JournalReviewState(initialRating: initialRating, initialReviewText: initialReviewText, itemId: itemId)
    }
    self.itemId = itemId; self.initialRating = initialRating; self.initialReviewText = initialReviewText
  }
}
