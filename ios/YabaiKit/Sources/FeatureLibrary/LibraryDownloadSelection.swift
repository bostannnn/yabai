import CoreModel

internal func sanitizeLibraryDownloadSelection(
  selectedIds: [String], renderedIds: ModelStringSet, selectableIds: ModelStringSet, isPaged: Bool
) -> [String] {
  selectedIds.filter { selectableIds.contains($0) || (isPaged && !renderedIds.contains($0)) }
}
internal func orderLibraryDownloadSelection(
  selectedIds: ModelStringSet, renderedIds: [String], isPaged: Bool
) -> [String] {
  let rendered = renderedIds.filter(selectedIds.contains)
  if !isPaged { return rendered }
  let renderedSet = ModelStringSet(renderedIds)
  return rendered + selectedIds.filter { !renderedSet.contains($0) }
}
public func libraryDownloadSelectableItems(
  screenSelectableItems: [ReadableItem]?, viewDownloadableItems: [ReadableItem], isPaged: Bool
) -> [ReadableItem] {
  guard let screenSelectableItems else { return viewDownloadableItems }
  return isPaged
    ? distinctBy(screenSelectableItems + viewDownloadableItems) { textKey($0.id) }
    : screenSelectableItems
}
