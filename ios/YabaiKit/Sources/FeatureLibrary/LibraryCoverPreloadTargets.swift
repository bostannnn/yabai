import CoreModel

public func buildLibraryCoverPreloadTargets(
  libraries: [Library], items: [ReadableItem], sourceType: SourceType
) throws -> [ReadableItem] {
  if sourceType == .LOCAL { return [] }
  let index = try LibrarySourceIndex.build(libraries: libraries, items: items)
  let roots = index.sourceItems(
    selectedSource: sourceType, selectedKavitaSeriesKey: nil, selectedStumpSeriesKey: nil)
  return distinctBy(
    (roots + index.issueGroupsFor(sourceType).values.flatMap { $0 }).filter {
      $0.sourceType == sourceType
    }
  ) { textKey($0.id) }
}
