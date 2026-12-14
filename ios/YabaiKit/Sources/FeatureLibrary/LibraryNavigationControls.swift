import CoreModel

internal func alphabetNavigationSections(sectionKeys: [String]) -> [String] {
  distinctText(sectionKeys).sorted {
    if textEquals($0, "#") != textEquals($1, "#") { return textEquals($0, "#") }
    return caseInsensitiveCompare($0, $1) < 0
  }
}
internal func alphabetSectionStarts(sectionKeys: [String?]) -> ModelStringMap<Int> {
  var result = ModelStringMap<Int>()
  for (index, section) in sectionKeys.enumerated() {
    if let section, result[section] == nil { result[section] = index }
  }
  return result
}
internal func activeAlphabetSection(
  sectionKeys: [String?], firstVisibleItemIndex: Int, leadingContentItemCount: Int
) -> String? {
  let index = firstVisibleItemIndex - leadingContentItemCount
  return sectionKeys.indices.contains(index) ? sectionKeys[index] : nil
}
internal func shouldShowLibraryBackToTop(
  firstVisibleItemIndex: Int, firstVisibleItemScrollOffset: Int, leadingContentItemCount: Int,
  columnCount: Int
) -> Bool {
  let revealIndex = leadingContentItemCount + max(columnCount, 1) * 2
  return firstVisibleItemIndex >= revealIndex
    || firstVisibleItemIndex > 0 && firstVisibleItemScrollOffset > 0
    || firstVisibleItemScrollOffset >= BackToTopOffsetThresholdPx
}
private let BackToTopOffsetThresholdPx = 240
