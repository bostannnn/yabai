import CoreModel
import GRDB
import Testing

@testable import CoreDatabase

func expectEqual<T: Equatable>(
  _ expected: T, _ actual: T, sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(actual == expected, sourceLocation: sourceLocation)
}
func expectNil<T>(_ actual: T?, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(actual == nil, sourceLocation: sourceLocation)
}
extension Array where Element: Hashable {
  func asSet() -> Set<Element> { Set(self) }
}
extension Array {
  func only() -> Element {
    precondition(count == 1)
    return self[0]
  }
}
extension Array where Element == ReadableItem {
  func byID() -> [String: ReadableItem] { Dictionary(uniqueKeysWithValues: map { ($0.id, $0) }) }
}
extension Array where Element == ListPreferenceEntity {
  func byListID() -> [String: ListPreferenceEntity] {
    Dictionary(uniqueKeysWithValues: map { ($0.listId, $0) })
  }
}
extension AsyncSequence {
  func firstValue() async throws -> Element {
    var iterator = makeAsyncIterator()
    return try #require(await iterator.next())
  }
}

func list(id: String) -> UserListEntity {
  UserListEntity(
    id: id, name: "List \(id)", description: nil, kind: "USER", orderMode: "CUSTOM",
    hideFinished: false, createdAtEpochMillis: 1, updatedAtEpochMillis: 1,
    lastOpenedAtEpochMillis: 0)
}
func entry(itemId: String) -> UserListEntryEntity {
  UserListEntryEntity(
    listId: "", itemId: itemId, position: 0, addedAtEpochMillis: 2, sourceType: "KAVITA",
    libraryId: "kavita:library:1", itemTitle: "Book \(itemId)", itemPrimaryText: nil,
    itemSecondaryText: nil,
    coverUrl: nil, itemKind: "COMIC", format: "CBZ")
}
func shelf(id: String, name: String = "Shelf", sourceType: String = "GRIMMORY") -> ServerListEntity
{
  ServerListEntity(
    id: id, sourceType: sourceType, kind: "GrimmoryShelf",
    remoteId: id.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).last.map(
      String.init) ?? id,
    name: name, icon: nil, iconType: nil, isPublic: false, isOwned: true, remoteSortField: nil,
    remoteItemCount: 0, orderMode: "Title", hideFinished: false, syncedAtEpochMillis: 1)
}
func item(listId: String, itemId: String) -> ServerListItemEntity {
  ServerListItemEntity(listId: listId, itemId: itemId, position: 0)
}
func journalEntry(
  itemId: String, reviewText: String, syncState: String,
  remoteReviewNoteId: String? = nil, remoteUpdatedAtEpochMillis: Int64? = nil
) -> ItemJournalEntryEntity {
  ItemJournalEntryEntity(
    itemId: itemId, sourceType: "KAVITA", libraryId: "library", itemTitle: itemId,
    coverUrl: nil, itemKind: "BOOK", format: "EPUB", rating: 7, reviewText: reviewText,
    reviewedAtEpochMillis: 100, updatedAtEpochMillis: 200, remoteReviewNoteId: remoteReviewNoteId,
    remoteUpdatedAtEpochMillis: remoteUpdatedAtEpochMillis, syncState: syncState)
}
func journalEvent(id: String, itemId: String, occurredAt: Int64) -> JournalReadingEventEntity {
  JournalReadingEventEntity(
    id: id, itemId: itemId, sourceType: "KAVITA", libraryId: "library", itemTitle: itemId,
    coverUrl: nil, itemKind: "BOOK", format: "EPUB", eventType: "FINISHED", fromPercent: 0,
    toPercent: 1,
    fromPage: nil, toPage: nil, pageCount: nil, occurredAtEpochMillis: occurredAt,
    syncState: "CLEAN")
}
func journalSession(
  id: String, itemId: String, syncState: String, startedAt: Int64 = 100,
  endedAt: Int64 = 200, remoteSessionId: String? = nil
) -> JournalReadingSessionEntity {
  JournalReadingSessionEntity(
    id: id, itemId: itemId, sourceType: "KAVITA", libraryId: "library", itemTitle: itemId,
    coverUrl: nil, itemKind: "BOOK", format: "EPUB", mediaType: "BOOK",
    startedAtEpochMillis: startedAt,
    endedAtEpochMillis: endedAt, durationMillis: endedAt - startedAt, fromPercent: nil,
    toPercent: nil,
    fromPage: nil, toPage: nil, pageCount: nil, remoteSessionId: remoteSessionId,
    syncState: syncState)
}
func kavitaLibrary(id: String = "kavita:library:libA", remoteId: String = "libA") -> LibraryEntity {
  LibraryEntity(
    id: id, sourceType: "KAVITA", title: "Library \(remoteId)", remoteId: remoteId,
    contentType: "COMICS")
}
func book(id: String, title: String, addedAt: Int64? = 1_000) -> ReadableItemEntity {
  ReadableItemEntity(
    id: id, sourceType: "KAVITA", libraryId: "libA", remoteId: id, isLocalImport: false,
    remoteFileId: nil, remoteFileType: nil, title: title, format: "EPUB", kind: "BOOK",
    pageCount: 100,
    coverUrl: nil, description: nil, addedAtEpochMillis: addedAt, bookAuthor: nil,
    bookAuthorsJson: nil,
    bookSeriesName: nil, bookPublishersJson: nil, bookGenresJson: nil, bookTagsJson: nil,
    bookLanguagesJson: nil,
    comicSeries: nil, comicIssueTitle: nil, comicVolume: nil, comicIssueNumber: nil,
    comicPublishersJson: nil,
    comicGenresJson: nil, comicTagsJson: nil, comicLanguagesJson: nil,
    updatedAtEpochMillis: addedAt ?? 0)
}
func comicIssue(id: String, seriesId: String, title: String) -> ReadableItemEntity {
  book(id: id, title: title).copy {
    $0.remoteFileType = seriesId
    $0.format = "CBZ"
    $0.kind = "COMIC"
    $0.comicSeries = "Series \(seriesId)"
  }
}
func progress(itemId: String, updatedAt: Int64) -> ReadingProgressEntity {
  ReadingProgressEntity(
    itemId: itemId, locatorType: "PERCENT", page: nil, cfi: nil, percent: 0.5,
    isFinished: false, isExplicitUnreadReset: false, syncState: "CLEAN",
    updatedAtEpochMillis: updatedAt)
}
func kavitaIssueEntity(id: String, seriesId: String, title: String, genre: String = "Action")
  -> ReadableItemEntity
{
  comicIssue(id: id, seriesId: seriesId, title: title).copy {
    $0.pageCount = 24
    $0.coverUrl = "https://kavita.example/api/Image/cover?seriesId=\(seriesId)&apiKey=abc"
    $0.comicIssueTitle = title
    $0.comicGenresJson = genre
  }
}
func kavitaBookEntity(id: String, title: String) -> ReadableItemEntity {
  book(id: id, title: title, addedAt: 2_000).copy {
    $0.pageCount = 300
    $0.bookAuthor = "Jane Roe"
    $0.bookAuthorsJson = "Jane Roe"
  }
}
