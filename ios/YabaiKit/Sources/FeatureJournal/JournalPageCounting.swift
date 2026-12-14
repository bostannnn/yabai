import CoreModel
import Foundation

extension JournalReadingEvent {
  func positivePageDelta() -> Int {
    knownPageDelta(fromPage, toPage, fromPercent, toPercent, pageCount)
  }
  func mediaType() -> JournalMediaType {
    classifyJournalMedia(sourceType: sourceType, itemKind: itemKind, format: format)
  }
}
extension JournalReadingSession {
  func positivePageDelta() -> Int {
    min(
      knownPageDelta(fromPage, toPage, fromPercent, toPercent, pageCount),
      journalPlausiblePages(mediaType, durationMillis))
  }
}
func journalItemPages(
  _ events: [JournalReadingEvent], _ sessions: [JournalReadingSession],
  _ sessionMillis: Int64? = nil
) -> Int {
  let millis = sessionMillis ?? sessions.reduce(0) { $0 + max(0, $1.durationMillis) }
  let sessionPages = sessions.reduce(0) { $0 + $1.positivePageDelta() }
  let eventPages = events.reduce(0) { $0 + $1.positivePageDelta() }
  let media = sessions.first?.mediaType ?? events.first?.mediaType()
  let held =
    !sessions.isEmpty
    ? media.map { min(eventPages, journalPlausiblePages($0, millis)) } ?? eventPages : eventPages
  return max(held, sessionPages)
}
func journalPlausiblePages(_ mediaType: JournalMediaType, _ millis: Int64) -> Int {
  kotlinInt(ceil(Double(max(0, millis)) / 60_000 * (mediaType == .BOOK ? 4 : 30))) + 3
}
private func knownPageDelta(
  _ fromPage: Int?, _ toPage: Int?, _ fromPercent: Double?, _ toPercent: Double?, _ pageCount: Int?
) -> Int {
  if let fromPage, let toPage, toPage > fromPage { return toPage - fromPage }
  guard let pageCount, let fromPercent, let toPercent else { return 0 }
  return kotlinInt(floor(max(0, toPercent - fromPercent) * Double(pageCount) + 0.5))
}
