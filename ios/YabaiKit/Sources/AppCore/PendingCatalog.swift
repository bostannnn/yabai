import CoreModel

/// Owned by the catalog emission. Resolve pending IDs without walking the catalog on each page.
struct PendingCatalog: Sendable {
  let items: [ReadableItem]
  private let positions: ModelStringMap<Int>
  private let sources: ModelOrderedSet<SourceType>

  init(_ items: [ReadableItem]) {
    self.items = items
    var positions = ModelStringMap<Int>()
    var sources = ModelOrderedSet<SourceType>()
    for (offset, item) in items.enumerated() where positions[item.id] == nil {
      positions[item.id] = offset
      sources.insert(item.sourceType)
    }
    self.positions = positions
    self.sources = sources
  }

  // The catalog always wins a duplicate. Avoid walking the UI's entire item array
  // for a selected book that cannot contribute to the overlay.
  func missingSelection(in state: AppUiState) -> ReadableItem? {
    guard let id = state.selectedItemId, positions[id] == nil else { return nil }
    return state.selectedItem
  }

  func resolvable(_ ids: ModelStringSet) -> ModelStringSet {
    ModelStringSet(firstOffsets(ids).map { items[$0].id })
  }

  private func firstOffsets(_ ids: ModelStringSet) -> [Int] {
    ids.compactMap { positions[$0] }.sorted().filter { items.indices.contains($0) }
  }

  /// Kotlin inserts the catalog first, then the selected item, then retained items.
  /// Only pending IDs need books, but even a non-pending book can establish a source.
  func resolve(
    _ ids: ModelStringSet, selected: ReadableItem?, retained: ModelStringMap<ReadableItem>
  ) -> (books: ModelStringMap<ReadableItem>, sources: ModelOrderedSet<SourceType>) {
    var books = ModelStringMap<ReadableItem>()
    var present = sources
    for offset in firstOffsets(ids) {
      let item = items[offset]
      books[item.id] = item
    }
    func append(_ item: ReadableItem) {
      guard positions[item.id] == nil, books[item.id] == nil else { return }
      present.insert(item.sourceType)
      if ids.contains(item.id) { books[item.id] = item }
    }
    if let selected { append(selected) }
    for (_, item) in retained where selected.map({ !textEquals($0.id, item.id) }) ?? true {
      append(item)
    }
    return (books, present)
  }
}
