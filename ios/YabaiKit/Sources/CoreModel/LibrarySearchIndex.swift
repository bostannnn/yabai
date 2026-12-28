import Foundation

/// The normalized fields depend only on the filtered rows. Keep parallel entries by
/// position, since two rows may have the same ID and still have different metadata.
package struct LibrarySearchIndex: Sendable {
  private let items: [ReadableItem]
  private let entries: [Entry]

  package init(_ items: [ReadableItem]) {
    self.items = items
    entries = items.map(Entry.init)
  }

  package func matches(
    query: String, tieBreaker: LibraryItemComparator?, preserveInputOrder: Bool
  ) -> [ReadableItem] {
    matches(tokens: words(normalizedSearchText(query)), tieBreaker: tieBreaker,
            preserveInputOrder: preserveInputOrder)
  }

  func matches(
    tokens: [String], tieBreaker: LibraryItemComparator?, preserveInputOrder: Bool
  ) -> [ReadableItem] {
    Self.matches(items, tokens, tieBreaker, preserveInputOrder, checkActive: {}) { offset, _ in
      entries.indices.contains(offset) ? entries[offset] : nil
    }
  }

  // The panel has one serial reader. Keep the normalized prefix even if typing interrupts a cold scan.
  package struct Incremental: Sendable {
    package let items: [ReadableItem]
    private var entries: [Entry] = []
    package init(_ items: [ReadableItem]) { self.items = items }

    package mutating func matches(
      query: String, tieBreaker: LibraryItemComparator?, visit: () -> Void = {}
    ) throws -> [ReadableItem] {
      try LibrarySearchIndex.matches(
        items, words(normalizedSearchText(query)), tieBreaker, false, checkActive: Task.checkCancellation
      ) { offset, item in
        visit()
        if entries.indices.contains(offset) { return entries[offset] }
        let entry = Entry(item)
        entries.append(entry)
        return entry
      }
    }
  }

  private static func matches(
    _ items: [ReadableItem], _ tokens: [String], _ tieBreaker: LibraryItemComparator?,
    _ preserveInputOrder: Bool, checkActive: () throws -> Void, entryAt: (Int, ReadableItem) -> Entry?
  ) rethrows -> [ReadableItem] {
    guard !tokens.isEmpty else { return items }
    let phrase = tokens.joined(separator: " ")
    var matches: [(offset: Int, rank: Int, item: ReadableItem, label: String)] = []
    for (offset, item) in items.enumerated() {
      try checkActive()
      if let entry = entryAt(offset, item), let rank = entry.rank(tokens, phrase) {
        matches.append((offset, rank, item, entry.label))
      }
    }
    if !preserveInputOrder {
      try matches.sort { a, b in
        try checkActive()
        if a.rank != b.rank { return a.rank < b.rank }
        let order = tieBreaker.map { $0(a.item, b.item) }
          ?? caseInsensitiveCompare(a.label, b.label)
        return order == 0 ? a.offset < b.offset : order < 0
      }
    }
    return try matches.map { try checkActive(); return $0.item }
  }

  private struct Entry: Sendable {
    let label: String
    let primary, secondary, metadata: [String]
    let primaryWords: [[String]]

    init(_ item: ReadableItem) {
      func normalize(_ values: [String?]) -> [String] {
        var result: [String] = []
        var previous: String?
        for case let raw? in values {
          if let previous, textEquals(previous, raw) { continue }
          previous = raw
          let value = normalizedSearchText(raw)
          if nonblank(value) != nil { result.append(value) }
        }
        return result
      }
      let f = item.facetMetadata()
      label = item.libraryDisplayLabel()
      primary = normalize([
        item.title, label, item.libraryPrimaryText(), item.comicMetadata?.series,
        item.bookMetadata?.seriesName,
      ])
      primaryWords = primary.map(words)
      secondary = normalize(
        [item.librarySecondaryText(), item.comicMetadata?.issueTitle, item.bookMetadata?.primaryAuthor()]
          + f.authors.map(Optional.some))
      metadata = normalize(
        [item.description, item.format.rawValue, item.comicMetadata?.volume, item.comicMetadata?.issueNumber]
          + (f.publishers + f.genres + f.tags + f.languages).map(Optional.some))
    }

    func rank(_ tokens: [String], _ phrase: String) -> Int? {
      // A word-prefix match also contains every token in that same primary field.
      func containsAll(_ values: [String]) -> Bool {
        for value in values where tokens.allSatisfy({ literalContains(value, $0) }) { return true }
        return false
      }
      if containsAll(primary) {
        if primary.contains(where: { textEquals($0, phrase) }) { return 0 }
        if tokens.count == 1 {
          return primaryWords.contains { row in row.contains { literalPrefix($0, phrase) } } ? 1 : 2
        }
        for row in primaryWords where tokens.count <= row.count {
          for start in 0...(row.count - tokens.count) {
            if zip(row[start...], tokens).allSatisfy({ literalPrefix($0, $1) }) { return 1 }
          }
        }
        return 2
      }
      if containsAll(secondary) { return 3 }
      if containsAll(metadata) { return 4 }
      return nil
    }
  }
}
