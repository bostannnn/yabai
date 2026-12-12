import YabaiUI

enum GrimmorySyncSteps {
  static let connecting = GrimmorySyncProgress(message: "Connecting", fraction: nil)
  static let bookList = GrimmorySyncProgress(message: "Getting the book list", fraction: nil)
  static func saving(_ catalogStepFraction: Float) -> GrimmorySyncProgress {
    GrimmorySyncProgress(
      message: "Saving the library", fraction: catalogStepFraction < 0.95 ? 0.02 : 0.06)
  }
  static let uploadingProgress = GrimmorySyncProgress(
    message: "Uploading reading progress", fraction: 0.08)
  static func readingHistory(loaded: Int, total: Int) -> GrimmorySyncProgress {
    let share: Float = total <= 0 ? 0 : min(1, max(0, Float(loaded) / Float(total)))
    let message =
      total <= 0
      ? "Reading history"
      : "Reading history · \(appCount(Int32(truncatingIfNeeded: loaded))) of \(appCount(Int32(truncatingIfNeeded: total))) \(total == 1 ? "book" : "books")"
    return GrimmorySyncProgress(message: message, fraction: 0.1 + 0.85 * share)
  }
  static let uploadingJournal = GrimmorySyncProgress(
    message: "Uploading journal changes", fraction: 0.96)
}
