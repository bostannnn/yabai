// Port of FinishedProgressJournalEvent.kt. Keep behavior aligned with Android.
import Foundation

extension ReadableItem {
  public func finishedProgressJournalEvent(
    sourceKey: String, occurredAtEpochMillis: Int64, toPercent: Double, toPage: Int?
  ) -> JournalReadingEvent {
    JournalReadingEvent(
      id: "\(sourceKey):progress:\(id):\(occurredAtEpochMillis)", itemId: id,
      sourceType: sourceType, libraryId: libraryId,
      itemTitle: title, coverUrl: coverUrl, itemKind: kind, format: format, eventType: .FINISHED,
      fromPercent: 0,
      toPercent: clamped(toPercent, 0, 1), fromPage: nil, toPage: toPage, pageCount: pageCount,
      occurredAtEpochMillis: occurredAtEpochMillis,
      remoteEventId: remoteId, remoteUpdatedAtEpochMillis: occurredAtEpochMillis, syncState: .CLEAN)
  }
}
