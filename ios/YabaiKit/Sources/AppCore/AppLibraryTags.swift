import CoreCommon
import CoreModel
import FeatureLibrary
import Observation

@MainActor @Observable
public final class AppLibraryTagsViewModel {
  private let store: any LibraryTagChoiceStore
  private let scope: TaskScope
  private let writer = SerialWriter()
  public private(set) var sortings: ModelOrderedMap<SourceType, LibraryTagSorting>?

  public init(store: any LibraryTagChoiceStore, scope: TaskScope) {
    self.store = store
    self.scope = scope
  }

  public func observeSortings() async throws {
    for try await stored in store.sortings {
      try Task.checkCancellation()
      sortings = stored
    }
    try Task.checkCancellation()
  }

  public func sort(source: SourceType, changes: [LibraryTagSortChange]) {
    guard !changes.isEmpty else { return }
    if let current = sortings {
      sortings?[source] = (current[source] ?? LibraryTagSorting()).with(changes)
    }
    writer.enqueue(on: scope) { [store] in
      try await store.sort(source: source, changes: changes)
    }
  }
}

@MainActor
public func rememberLibraryTagSortingContext(
  tagsViewModel: AppLibraryTagsViewModel?, items: [ReadableItem],
  coverImageUrlProvider: @escaping @MainActor @Sendable (ReadableItem, LibraryCoverImageVariant) -> String?,
  onOpenTagSettings: @escaping @Sendable (SourceType) -> Void
) -> LibraryTagSortingContext {
  guard let tagsViewModel else { return .Empty }
  return LibraryTagSortingContext(
    sortingBySource: tagsViewModel.sortings, items: items,
    onSort: { tagsViewModel.sort(source: $0, changes: $1) },
    coverImageUrlProvider: coverImageUrlProvider, onOpenTagSettings: onOpenTagSettings)
}

@concurrent public func settingsTagsSummary(context: LibraryTagSortingContext) async -> String {
  guard let sortings = context.sortingBySource else { return "Where Filters shows each tag" }
  return libraryTagsSummary(items: context.items, sortingBySource: sortings)
}
