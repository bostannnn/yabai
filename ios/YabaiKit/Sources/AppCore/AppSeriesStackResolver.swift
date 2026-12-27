import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderCore

public struct AppSeriesStackResolver: Sendable {
  private let lookup: any ReadableItemLookup
  private let assembler: AppLibraryStateAssembler
  private let store: any ReaderSessionStore

  public init(
    readableItemLookup: any ReadableItemLookup, libraryStateAssembler: AppLibraryStateAssembler,
    readerSessionStore: any ReaderSessionStore
  ) {
    lookup = readableItemLookup
    assembler = libraryStateAssembler
    store = readerSessionStore
  }

  @concurrent public func resolve(roots: [ReadableItem]) async throws -> ModelStringMap<LibrarySeriesStack> {
    var batches = ModelOrderedMap<SourceType, [ReadableItem]>()
    for root in roots where root.isComicSeries { batches[root.sourceType, default: []].append(root) }
    var stacks = ModelStringMap<LibrarySeriesStack>()
    for (source, batch) in batches {
      try Task.checkCancellation()
      // The badge projection only supplies membership. Hydrate all the jackets together.
      let rows = try await lookup.getMemberItemsForRoots(source: source, rootIds: batch.map(\.id))
      guard !rows.isEmpty else { continue }
      let members = try await lookup.getItemsByIds(itemIds: rows.map(\.id))
      let groups = try deriveSeriesGrouping(sourceType: source, items: members).issuesBySeriesKey
      let progress = try assembler.summaries(members, from: store)
      for root in batch {
        try Task.checkCancellation()
        guard let key = root.remoteId, let group = groups[key], let first = group.first else { continue }
        stacks[root.id] = librarySeriesStack(
          issues: group.sortedInCanonicalSeriesIssueOrder(), progressByItemId: progress)
          ?? LibrarySeriesStack(front: first, behind: [])
      }
    }
    try Task.checkCancellation()
    return stacks
  }
}
