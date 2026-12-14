import Synchronization

/// Kotlin's synchronized `by lazy`: one index per entries value, safe for concurrent readers.
final class JournalEntryIndex: Sendable {
  private let storage = Mutex<ModelStringMap<ItemJournalEntry>?>(nil)

  func value(for entries: [ItemJournalEntry]) -> ModelStringMap<ItemJournalEntry> {
    storage.withLock { cached in
      if let cached { return cached }
      let index = ModelStringMap(entries.map { ($0.itemId, $0) })
      cached = index
      return index
    }
  }
}

extension JournalSnapshot {
  // The derived cache is not part of Kotlin data-class equality/hashCode.
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.events == rhs.events && lhs.sessions == rhs.sessions && lhs.entries == rhs.entries
      && lhs.itemSummaries == rhs.itemSummaries && lhs.monthStats == rhs.monthStats
      && lhs.yearStats == rhs.yearStats
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(events)
    hasher.combine(sessions)
    hasher.combine(entries)
    hasher.combine(itemSummaries)
    hasher.combine(monthStats)
    hasher.combine(yearStats)
  }
}
