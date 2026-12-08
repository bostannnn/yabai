import CoreModel
import Foundation

extension JournalReadingEventEntity {
  public func toDomain() -> JournalReadingEvent {
    JournalReadingEvent(
      id: id,
      itemId: itemId,
      sourceType: SourceType(rawValue: sourceType) ?? .LOCAL,
      libraryId: libraryId,
      itemTitle: itemTitle,
      coverUrl: coverUrl,
      itemKind: ReadableItemKind(rawValue: itemKind) ?? .BOOK,
      format: FormatType(rawValue: format) ?? .EPUB,
      eventType: JournalReadingEventType(rawValue: eventType) ?? .CONTINUED,
      fromPercent: fromPercent,
      toPercent: toPercent,
      fromPage: fromPage,
      toPage: toPage,
      pageCount: pageCount,
      occurredAtEpochMillis: occurredAtEpochMillis,
      remoteEventId: remoteEventId,
      remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis,
      syncState: SyncState(rawValue: syncState) ?? .CLEAN
    )
  }
}

extension JournalReadingEvent {
  public func toEntity() -> JournalReadingEventEntity {
    JournalReadingEventEntity(
      id: id,
      itemId: itemId,
      sourceType: sourceType.rawValue,
      libraryId: libraryId,
      itemTitle: itemTitle,
      coverUrl: coverUrl,
      itemKind: itemKind.rawValue,
      format: format.rawValue,
      eventType: eventType.rawValue,
      fromPercent: fromPercent,
      toPercent: toPercent,
      fromPage: fromPage,
      toPage: toPage,
      pageCount: pageCount,
      occurredAtEpochMillis: occurredAtEpochMillis,
      remoteEventId: remoteEventId,
      remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis,
      syncState: syncState.rawValue
    )
  }
}

extension JournalReadingSessionEntity {
  public func toDomain() -> JournalReadingSession {
    JournalReadingSession(
      id: id,
      itemId: itemId,
      sourceType: SourceType(rawValue: sourceType) ?? .LOCAL,
      libraryId: libraryId,
      itemTitle: itemTitle,
      coverUrl: coverUrl,
      itemKind: ReadableItemKind(rawValue: itemKind) ?? .BOOK,
      format: FormatType(rawValue: format) ?? .EPUB,
      mediaType: JournalMediaType(rawValue: mediaType) ?? .BOOK,
      startedAtEpochMillis: startedAtEpochMillis,
      endedAtEpochMillis: endedAtEpochMillis,
      durationMillis: durationMillis,
      fromPercent: fromPercent,
      toPercent: toPercent,
      fromPage: fromPage,
      toPage: toPage,
      pageCount: pageCount,
      remoteSessionId: remoteSessionId,
      remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis,
      syncState: SyncState(rawValue: syncState) ?? .CLEAN
    )
  }
}

extension JournalReadingSession {
  public func toEntity() -> JournalReadingSessionEntity {
    JournalReadingSessionEntity(
      id: id,
      itemId: itemId,
      sourceType: sourceType.rawValue,
      libraryId: libraryId,
      itemTitle: itemTitle,
      coverUrl: coverUrl,
      itemKind: itemKind.rawValue,
      format: format.rawValue,
      mediaType: mediaType.rawValue,
      startedAtEpochMillis: startedAtEpochMillis,
      endedAtEpochMillis: endedAtEpochMillis,
      durationMillis: durationMillis,
      fromPercent: fromPercent,
      toPercent: toPercent,
      fromPage: fromPage,
      toPage: toPage,
      pageCount: pageCount,
      remoteSessionId: remoteSessionId,
      remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis,
      syncState: syncState.rawValue
    )
  }
}

extension ItemJournalEntryEntity {
  public func toDomain() -> ItemJournalEntry {
    ItemJournalEntry(
      itemId: itemId,
      sourceType: SourceType(rawValue: sourceType) ?? .LOCAL,
      libraryId: libraryId,
      itemTitle: itemTitle,
      coverUrl: coverUrl,
      itemKind: ReadableItemKind(rawValue: itemKind) ?? .BOOK,
      format: FormatType(rawValue: format) ?? .EPUB,
      rating: rating,
      reviewText: reviewText,
      reviewedAtEpochMillis: reviewedAtEpochMillis,
      updatedAtEpochMillis: updatedAtEpochMillis,
      remoteEntryId: remoteEntryId,
      remoteReviewNoteId: remoteReviewNoteId,
      remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis,
      syncState: SyncState(rawValue: syncState) ?? .CLEAN
    )
  }
}

extension ItemJournalEntry {
  public func toEntity() -> ItemJournalEntryEntity {
    ItemJournalEntryEntity(
      itemId: itemId,
      sourceType: sourceType.rawValue,
      libraryId: libraryId,
      itemTitle: itemTitle,
      coverUrl: coverUrl,
      itemKind: itemKind.rawValue,
      format: format.rawValue,
      rating: rating,
      reviewText: reviewText,
      reviewedAtEpochMillis: reviewedAtEpochMillis,
      updatedAtEpochMillis: updatedAtEpochMillis,
      remoteEntryId: remoteEntryId,
      remoteReviewNoteId: remoteReviewNoteId,
      remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis,
      syncState: syncState.rawValue
    )
  }
}
