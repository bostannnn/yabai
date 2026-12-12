import CoreModel

public final class LibraryTagSortingContext: Sendable {
  public let sortingBySource: ModelOrderedMap<SourceType, LibraryTagSorting>?
  public let items: [ReadableItem]
  public let onSort: @MainActor @Sendable (SourceType, [LibraryTagSortChange]) -> Void
  public let coverImageUrlProvider: @MainActor @Sendable (ReadableItem, LibraryCoverImageVariant) -> String?
  public let onOpenTagSettings: (@Sendable (SourceType) -> Void)?
  public init(
    sortingBySource: ModelOrderedMap<SourceType, LibraryTagSorting>?, items: [ReadableItem],
    onSort: @escaping @MainActor @Sendable (SourceType, [LibraryTagSortChange]) -> Void,
    coverImageUrlProvider: @escaping @MainActor @Sendable (ReadableItem, LibraryCoverImageVariant) -> String?,
    onOpenTagSettings: (@Sendable (SourceType) -> Void)?
  ) {
    self.sortingBySource = sortingBySource
    self.items = items
    self.onSort = onSort
    self.coverImageUrlProvider = coverImageUrlProvider
    self.onOpenTagSettings = onOpenTagSettings
  }
  public func sortingFor(source: SourceType) -> LibraryTagSorting? {
    sortingBySource.map { $0[source] ?? LibraryTagSorting() }
  }
  public static let Empty = LibraryTagSortingContext(
    sortingBySource: [:], items: [], onSort: { _, _ in }, coverImageUrlProvider: { _, _ in nil },
    onOpenTagSettings: nil)
}
