import CoreModel
import YabaiUI

internal struct LibraryTagsPageModel: Hashable, Sendable {
  let entries: [LibraryTagEntry]
  let new: [LibraryTagEntry]
  let sorted: [LibraryTagEntry]
  init(entries: [LibraryTagEntry]) {
    self.entries = entries
    new = entries.filter(\.isNew)
    sorted = entries.filter { !$0.isNew }
  }
  var reviewsGuesses: Bool { new.count > NewRowLimit }
}
internal func libraryTagsPageModel(
  items: [ReadableItem], source: SourceType, sorting: LibraryTagSorting
) -> LibraryTagsPageModel {
  LibraryTagsPageModel(
    entries: libraryTagEntries(items.filter { $0.sourceType == source }, sorting))
}
internal func libraryTagsByRegion(
  entries: [LibraryTagEntry], placement: (LibraryTagEntry) -> LibraryTagChoice
) -> [(LibraryPlaceRegion, [LibraryTagEntry])] {
  var groups = ModelOrderedMap<LibraryPlaceRegion, [LibraryTagEntry]>()
  for entry in entries where placement(entry).kind == .PLACE {
    groups[placement(entry).region ?? .ELSEWHERE, default: []].append(entry)
  }
  return LibraryPlaceRegion.allCases.compactMap { region in groups[region].map { (region, $0) } }
}
internal func libraryTagsByTime(entries: [LibraryTagEntry]) -> (
  [LibraryTagEntry], [LibraryTagEntry]
) {
  let timeline = entries.filter { libraryEraSlot($0.name) != nil }.sorted {
    (libraryEraSlot($0.name)?.order ?? 0) < (libraryEraSlot($1.name)?.order ?? 0)
  }
  return (timeline, entries.filter { libraryEraSlot($0.name) == nil })
}
internal func libraryTagNewRowLine(entry: LibraryTagEntry) -> String {
  let books = bookCountLabel(count: entry.count)
  let region = entry.guess?.region
  switch entry.field {
  case .TAG:
    switch entry.guess?.kind {
    case .PLACE: return "\(books) · Looks like a place · \((region ?? .ELSEWHERE).label)"
    case .ERA: return "\(books) · Looks like a time"
    default: return "\(books) · No guess, in About for now"
    }
  case .LOCATION:
    return region.map { "Location · \(books) · Looks like \($0.label)" }
      ?? "Location · \(books) · No region guess"
  }
}
internal func libraryTagNewRowAction(entry: LibraryTagEntry) -> String {
  if entry.guess != nil { return "Accept" }
  return entry.field == .LOCATION ? "Pick a region" : "Keep in About"
}
public func libraryTagsSummary(
  items: [ReadableItem], sortingBySource: ModelOrderedMap<SourceType, LibraryTagSorting>
) -> String {
  var grouped = ModelOrderedMap<SourceType, [ReadableItem]>()
  for item in items { grouped[item.sourceType, default: []].append(item) }
  let waiting = grouped.reduce(0) {
    $0
      + libraryTagEntries($1.value, sortingBySource[$1.key] ?? LibraryTagSorting()).filter(\.isNew)
      .count
  }
  let anySorted = sortingBySource.values.contains {
    !$0.tags.isEmpty || !$0.locationRegions.isEmpty
  }
  if waiting == 0 { return "Where Filters shows each tag" }
  if !anySorted { return waiting == 1 ? "1 tag to check" : "\(waiting) tags to check" }
  return waiting == 1 ? "1 new tag" : "\(waiting) new tags"
}
internal let NewRowLimit = 10
internal func bookCountLabel(count: Int) -> String {
  count == 1 ? "1 book" : "\(appCount(Int32(clamping: count))) books"
}
