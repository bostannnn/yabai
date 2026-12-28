// Only the replacement call inherits this snapshot through the repository.
// A row that was dirty at the start is absent, even if settlement later makes
// it clean without changing its edit timestamp.
package struct JournalPull: Sendable {
  @TaskLocal package static var current: JournalPull?

  package let source: SourceType
  package let clean: ModelStringMap<ItemJournalEntry>

  package init(source: SourceType, clean: [ItemJournalEntry]) {
    self.source = source
    self.clean = ModelStringMap(clean.map { ($0.itemId, $0) })
  }
}
