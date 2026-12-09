import CoreModel

/// The lazy list index of `letter`'s group label on a facet page: the top spacer, then each group's label
/// and values in turn. Nil when the page has no group for it.
func libraryFacetPageLetterIndex(_ groups: [LibraryFacetPageGroup], _ letter: String) -> Int? {
  var index = 1
  for group in groups {
    if textEquals(group.title, letter) { return index }
    index += 1 + group.values.count
  }
  return nil
}
