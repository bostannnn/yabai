// Port of JournalReadingPace.kt. Keep behavior aligned with Android.
import Foundation

public enum JournalPaceError: Error { case notANumber }
extension JournalSnapshot {
  public func readingTimeLeftMillis(_ itemId: String, fraction: Float) throws -> Int64? {
    let left = 1.0 - Double(clamped(fraction, 0, 1))
    if left <= 0 { return nil }
    var millis: Int64 = 0
    var share = 0.0
    for session in sessions {
      guard textEquals(session.itemId, itemId), session.durationMillis > 0,
        let from = session.fromPercent, let to = session.toPercent
      else { continue }
      if to <= from { continue }
      millis = millis &+ session.durationMillis
      share += to - from
    }
    if millis < 5 * 60_000 || share < 0.02 { return nil }
    let result = Double(millis) * left / share
    guard !result.isNaN else { throw JournalPaceError.notANumber }
    if result >= Double(Int64.max) { return Int64.max }
    if result <= Double(Int64.min) { return Int64.min }
    // Adding 0.5 first changes odd integers at 2^52. Compare the fractional part instead.
    let integral = floor(result)
    return Int64(result - integral >= 0.5 ? integral + 1 : integral)
  }
}
