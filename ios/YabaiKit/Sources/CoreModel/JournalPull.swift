// Only the replacement call inherits this snapshot through the repository.
// A row that was dirty at the start is absent, even if settlement later makes
// it clean without changing its edit timestamp.
package struct JournalPull: Sendable {
  @TaskLocal package static var current: JournalPull?

  package let source: SourceType
  package let clean: ModelStringMap<ItemJournalEntry>
  /// Every book the journal knew at the start, by an entry in any state, an event or a session.
  package let items: ModelStringSet

  package init(source: SourceType, clean: [ItemJournalEntry], items: ModelStringSet = []) {
    self.source = source
    self.clean = ModelStringMap(clean.map { ($0.itemId, $0) })
    self.items = items
  }
}
