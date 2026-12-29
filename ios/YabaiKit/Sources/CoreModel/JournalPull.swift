// Only the replacement call inherits this snapshot through the repository.
// A row that was dirty at the start is absent, even if settlement later makes
// it clean without changing its edit timestamp.
package struct JournalPull: Sendable {
  @TaskLocal package static var current: JournalPull?

  package let source: SourceType
  package let clean: ModelStringMap<ItemJournalEntry>
  /// Every book the journal has known since the sync began, by an entry in any state, an event or a session.
  package let items: ModelStringSet

  package init(source: SourceType, clean: [ItemJournalEntry], items: ModelStringSet = []) {
    self.source = source
    self.clean = ModelStringMap(clean.map { ($0.itemId, $0) })
    self.items = items
  }
}

extension JournalRepository? {
  /// Read before the book list, which can take minutes: a journal removed from here on stays removed.
  /// When it can't be read, the pull still remembers what it finds itself.
  package func itemIdsAtStart(of source: SourceType) async throws -> ModelStringSet {
    guard let self else { return [] }
    let known = try await runSuspendCatching { try await self.getJournalItemIdsForSource(sourceType: source) }
    return (try? known.get()) ?? []
  }
}
