import CoreModel

/// The top spacer occupies index zero. Selected is a group but never a letter.
func libraryFacetLetterStarts(_ groups: [LibraryFacetPageGroup]) -> ModelStringMap<Int> {
    var starts = ModelStringMap<Int>()
    var index = 1
    for group in groups {
        if !textEquals(group.title, SelectedGroupTitle) { starts[group.title] = index }
        index += 1 + group.values.count
    }
    return starts
}
