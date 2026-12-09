import CoreDatabase
import CoreModel
import GRDB

public protocol LibraryTagChoiceStore: Sendable {
  var sortings: ModelFlow<ModelOrderedMap<SourceType, LibraryTagSorting>> { get }
  func sort(source: SourceType, changes: [LibraryTagSortChange]) async throws
}
public final class DatabaseLibraryTagChoiceStore: LibraryTagChoiceStore {
  private let dao: LibraryTagChoiceDao
  private let clock: @Sendable () -> Int64
  public init(
    dao: LibraryTagChoiceDao, clock: @escaping @Sendable () -> Int64 = { currentEpochMillis() }
  ) {
    self.dao = dao
    self.clock = clock
  }
  public var sortings: ModelFlow<ModelOrderedMap<SourceType, LibraryTagSorting>> {
    ModelFlow { [dao] in
      // Pull the observation from the collecting task: no unowned forwarding task.
      let cursor = TagChoiceCursor(dao.observeChoices().makeAsyncIterator())
      return AsyncThrowingStream(unfolding: { try await cursor.next() })
    }
  }
  public func sort(source: SourceType, changes: [LibraryTagSortChange]) async throws {
    if changes.isEmpty { return }
    let now = clock()
    try Task.checkCancellation()
    try await dao.putChoices(
      choices: changes.map { $0.toEntity(source: source, chosenAtEpochMillis: now) })
    try Task.checkCancellation()
  }
}
private actor TagChoiceCursor {
  private var iterator: AsyncValueObservation<[LibraryTagChoiceEntity]>.AsyncIterator
  init(_ iterator: sending AsyncValueObservation<[LibraryTagChoiceEntity]>.AsyncIterator) {
    self.iterator = iterator
  }
  func next() async throws -> ModelOrderedMap<SourceType, LibraryTagSorting>? {
    var current = iterator
    let rows = try await current.next(isolation: self)
    iterator = current
    return rows?.toLibraryTagSortings()
  }
}
extension LibraryTagSortChange {
  internal func toEntity(source: SourceType, chosenAtEpochMillis: Int64) -> LibraryTagChoiceEntity {
    let kind = field == .LOCATION ? LibraryTagKind.PLACE : choice.kind
    let region: LibraryPlaceRegion? =
      kind != .PLACE ? nil : field == .LOCATION ? choice.region ?? .ELSEWHERE : choice.region
    return LibraryTagChoiceEntity(
      sourceType: source.rawValue, field: field.rawValue, tagKey: libraryTagKey(name),
      kind: kind.rawValue, region: region?.rawValue, chosenAtEpochMillis: chosenAtEpochMillis)
  }
}
extension Array where Element == LibraryTagChoiceEntity {
  internal func toLibraryTagSortings() -> ModelOrderedMap<SourceType, LibraryTagSorting> {
    var grouped = ModelOrderedMap<SourceType, [LibraryTagChoiceEntity]>()
    for row in self {
      if let source: SourceType = tagEnum(row.sourceType) {
        grouped[source, default: []].append(row)
      }
    }
    return ModelOrderedMap(
      grouped.map { source, rows in
        var tags = ModelStringMap<LibraryTagChoice>()
        var regions = ModelStringMap<LibraryPlaceRegion>()
        for row in rows {
          if textEquals(row.field, LibraryTagField.TAG.rawValue),
            let kind: LibraryTagKind = tagEnum(row.kind)
          {
            tags[row.tagKey] = LibraryTagChoice(kind: kind, region: row.region.flatMap(tagEnum))
          }
          if textEquals(row.field, LibraryTagField.LOCATION.rawValue) {
            regions[row.tagKey] = row.region.flatMap(tagEnum) ?? .ELSEWHERE
          }
        }
        return (source, LibraryTagSorting(tags: tags, locationRegions: regions))
      })
  }
}
private func tagEnum<T: CaseIterable & RawRepresentable>(_ name: String) -> T?
where T.RawValue == String {
  T.allCases.first { textEquals($0.rawValue, name) }
}
