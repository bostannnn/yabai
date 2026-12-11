import CoreDatabase
import CoreModel
import FeatureLibrary
import GRDB
import Testing

@testable import FeatureLists

func listBook(_ id: String, source: SourceType = .KAVITA, format: FormatType = .CBZ) -> ReadableItem
{
  ReadableItem(
    id: id, sourceType: source, libraryId: "kavita:library:1", title: "Book \(id)", format: format)
}
func testList(
  _ id: String = "list:a", name: String = "List", kind: UserListKind = .User,
  entries: [UserListEntry] = [], opened: Int64 = 0
) -> UserList {
  UserList(
    id: id, name: name, description: nil, kind: kind, order: .Custom, hideFinished: false,
    createdAtEpochMillis: 1, updatedAtEpochMillis: 1, lastOpenedAtEpochMillis: opened,
    entries: entries)
}
func entry(_ id: String, _ position: Int, added: Int64 = 1) -> UserListEntry {
  listBook(id).toUserListEntry(position: position, addedAtEpochMillis: added)
}
func items(_ ids: String...) -> ModelStringMap<ReadableItem> {
  ModelStringMap(ids.map { ($0, listBook($0)) })
}
func finished(_ at: Int64 = 1) -> ItemProgressSummary {
  ItemProgressSummary(label: "Finished", fraction: 1, lastReadAtEpochMillis: at, isFinished: true)
}
func started(_ at: Int64) -> ItemProgressSummary {
  ItemProgressSummary(label: "40%", fraction: 0.4, lastReadAtEpochMillis: at)
}
func firstValue<T: Sendable>(_ flow: ModelFlow<T>) async throws -> T {
  for try await value in flow { return value }
  throw ListsError.illegalState("No emission")
}
// Kotlin single(): fail for both missing and extra results before returning an element.
func single<T>(_ values: [T], sourceLocation: SourceLocation = #_sourceLocation) throws -> T {
  try #require(values.count == 1, sourceLocation: sourceLocation)
  return try #require(values.first, sourceLocation: sourceLocation)
}
