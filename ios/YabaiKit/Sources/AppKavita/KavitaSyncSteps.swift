import CoreModel
import YabaiUI

enum KavitaSyncSteps {
  static let connecting = KavitaSyncProgress(message: "Connecting", fraction: nil)
  static let bookList = KavitaSyncProgress(message: "Getting the book list", fraction: nil)
  static let checkingChanges = KavitaSyncProgress(message: "Checking for changes", fraction: nil)

  static func bookDetails(loaded: Int, total: Int) -> KavitaSyncProgress {
    KavitaSyncProgress(
      message: "Book details · \(count(loaded)) of \(count(total)) series",
      fraction: 0.78 * shareOf(loaded, total))
  }

  static func readingProgress(loaded: Int, total: Int) -> KavitaSyncProgress {
    KavitaSyncProgress(
      message:
        "Reading progress · \(count(loaded)) of \(count(total)) \(total == 1 ? "book" : "books")",
      fraction: 0.78 + 0.02 * shareOf(loaded, total))
  }

  static func saving(_ catalogStepFraction: Float) -> KavitaSyncProgress {
    KavitaSyncProgress(
      message: "Saving the library", fraction: catalogStepFraction < 0.95 ? 0.82 : 0.86)
  }

  static let uploadingProgress = KavitaSyncProgress(
    message: "Uploading reading progress", fraction: 0.88)
  static let readingHistory = KavitaSyncProgress(message: "Reading history", fraction: 0.92)
  static let uploadingJournal = KavitaSyncProgress(
    message: "Uploading journal changes", fraction: 0.96)

  private static func count(_ value: Int) -> String { appCount(Int32(truncatingIfNeeded: value)) }
  private static func shareOf(_ loaded: Int, _ total: Int) -> Float {
    total <= 0 ? 0 : clamped(Float(loaded) / Float(total), 0, 1)
  }
}
