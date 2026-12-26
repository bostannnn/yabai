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

struct LibraryFacetRows: Sendable {
    enum Target: Hashable, Sendable {
        case top, heading(String), value([UInt16], selected: Bool)
    }
    struct Row: Identifiable, Sendable {
        let id: Target
        let group: String
        let value: LibraryFacetPageValue?
    }
    let letters: [String]
    let lettered: Bool
    let rows: [Row]
    let starts: ModelStringMap<Int>
    let groupByID: [Target: String]

    init(groups: [LibraryFacetPageGroup], letters: [String], lettered: Bool) {
        self.letters = letters
        self.lettered = lettered
        starts = libraryFacetLetterStarts(groups)
        var items = [Row(id: .top, group: "", value: nil)]
        var lookup: [Target: String] = [:]
        for group in groups {
            let heading = Target.heading(group.title)
            items.append(Row(id: heading, group: group.title, value: nil))
            lookup[heading] = group.title
            for value in group.values {
                let id = Target.value(textKey(value.value), selected: value.selected)
                items.append(Row(id: id, group: group.title, value: value))
                lookup[id] = group.title
            }
        }
        rows = items
        groupByID = lookup
    }
}
