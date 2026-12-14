import CoreDatabase
import CoreModel

public struct FetchedDescription: Hashable, Sendable {
  public let text: String?
  public init(_ text: String?) { self.text = text }
}
public protocol RemoteBookDescriptionSource: Sendable {
  func fetch(_ item: ReadableItem) async throws -> FetchedDescription?
}
internal protocol ItemDetailsStore: Sendable {
  func catalogDescription(_ itemId: String) async throws -> String?
  func get(_ itemId: String) async throws -> ItemDetailsEntity?
  func put(_ details: ItemDetailsEntity) async throws
}
internal struct DatabaseItemDetailsStore: ItemDetailsStore {
  let dao: ItemDetailsDao
  func catalogDescription(_ itemId: String) async throws -> String? {
    try await dao.getCatalogDescription(itemId: itemId)
  }
  func get(_ itemId: String) async throws -> ItemDetailsEntity? {
    try await dao.getDetails(itemId: itemId)
  }
  func put(_ details: ItemDetailsEntity) async throws {
    try await dao.insertOrReplace(details: details)
  }
}
public final class BookDescriptionRepository: LibraryBookDescriptionLoader {
  private let details: any ItemDetailsStore
  private let sourceFor: @Sendable (SourceType) -> (any RemoteBookDescriptionSource)?
  private let nowEpochMillis: @Sendable () -> Int64
  public init(
    dao: ItemDetailsDao,
    sourceFor: @escaping @Sendable (SourceType) -> (any RemoteBookDescriptionSource)?,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    details = DatabaseItemDetailsStore(dao: dao)
    self.sourceFor = sourceFor
    self.nowEpochMillis = nowEpochMillis
  }
  internal init(
    details: any ItemDetailsStore,
    sourceFor: @escaping @Sendable (SourceType) -> (any RemoteBookDescriptionSource)?,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    self.details = details
    self.sourceFor = sourceFor
    self.nowEpochMillis = nowEpochMillis
  }
  public func description(_ item: ReadableItem) async throws -> String? {
    do {
      try Task.checkCancellation()
      if let catalog = try await details.catalogDescription(item.id), nonblank(catalog) != nil {
        try Task.checkCancellation()
        return catalog
      }
      let result = try await serverDescription(item) ?? item.description
      try Task.checkCancellation()
      return result
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      return item.description
    }
  }
  private func serverDescription(_ item: ReadableItem) async throws -> String? {
    let stored = try await details.get(item.id)
    if let stored, nowEpochMillis() &- stored.updatedAtEpochMillis < Self.RefreshAfterMillis {
      return stored.description
    }
    guard let fetched = try await sourceFor(item.sourceType)?.fetch(item) else {
      return stored?.description
    }
    try await details.put(
      ItemDetailsEntity(
        itemId: item.id, description: fetched.text, updatedAtEpochMillis: nowEpochMillis()))
    return fetched.text
  }
  private static let RefreshAfterMillis: Int64 = 30 * 24 * 60 * 60 * 1000
}

extension FetchedDescription {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.text.map(textKey) == rhs.text.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.text.map(textKey))
  }
}
