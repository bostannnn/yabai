import CoreModel

internal func libraryItemPageCount(item: ReadableItem, progress: ItemProgressSummary?) -> Int? {
  item.libraryPageCount()
    ?? progress?.pageCount.flatMap { $0 > 0 && item.format != .EPUB ? $0 : nil }
}
internal func buildPageCountByItemId(
  input: LibraryDerivedStateInput, sourceIndex: LibrarySourceIndex, sourceItems: [ReadableItem],
  progressByItemId: ModelStringMap<ItemProgressSummary>
) -> ModelStringMap<Int> {
  var result = ModelStringMap<Int>()
  for item in sourceItems {
    var issues: [ReadableItem] = []
    if !input.isSeriesBrowseActive {
      if (item.sourceType == .KAVITA && item.isSeriesContainer()) {
        issues = item.remoteId.flatMap { sourceIndex.issueGroupsFor(.KAVITA)[$0] } ?? []
      } else if (item.sourceType == .STUMP && item.isSeriesContainer()) {
        issues = item.remoteId.flatMap { sourceIndex.issueGroupsFor(.STUMP)[$0] } ?? []
      }
    }
    if issues.isEmpty {
      result[item.id] = libraryItemPageCount(item: item, progress: progressByItemId[item.id])
    } else {
      let counts = issues.compactMap {
        libraryItemPageCount(item: $0, progress: progressByItemId[$0.id])
      }
      if !counts.isEmpty {
        result[item.id] = Int(counts.reduce(Int32(0)) { $0 &+ Int32(truncatingIfNeeded: $1) })
      }
    }
  }
  return result
}
