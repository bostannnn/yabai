import CoreModel

/// The scaffold may recreate its context (including callbacks) without changing the books.
actor LibraryFilterTagIndex {
    private var pool: [ReadableItem] = []
    private var source: SourceType?
    private var sorting = LibraryTagSorting()
    private var targets = LibraryFilterTagTargets()

    func resolve(_ items: [ReadableItem], source: SourceType, sorting: LibraryTagSorting) -> LibraryFilterTagTargets {
        if self.source == source, self.sorting == sorting, pool == items { return targets }
        let entries = libraryTagEntries(items.filter { $0.sourceType == source }, sorting)
        targets = LibraryFilterTagTargets(entries, source: source)
        self.source = source
        self.sorting = sorting
        pool = items
        return targets
    }
}

final class LibraryFilterTagTargets: Sendable {
    private let tags, locations, countries, periods: ModelStringMap<LibraryTagSortTarget>

    init(_ entries: [LibraryTagEntry] = [], source: SourceType = .LOCAL) {
        var tags = ModelStringMap<LibraryTagSortTarget>()
        var locations = tags
        var countries = ModelStringMap<[LibraryTagSortTarget]>()
        var periods = countries
        for entry in entries {
            let target = LibraryTagSortTarget(source: source, field: entry.field, name: entry.name)
            let key = libraryTagKey(entry.name)
            if entry.field == .LOCATION { locations[key] = target } else { tags[key] = target }
            if entry.shownAs.kind == .PLACE, let country = libraryPlaceCountry(entry.name) {
                countries[country, default: []].append(target)
            }
            if entry.field == .TAG, entry.shownAs.kind == .ERA, let period = libraryEraSlot(entry.name) {
                periods[period.label, default: []].append(target)
            }
        }
        self.tags = tags
        self.locations = locations
        self.countries = ModelStringMap(countries.compactMap { key, group in group.count == 1 ? group.first.map { (key, $0) } : nil })
        self.periods = ModelStringMap(periods.compactMap { key, group in group.count == 1 ? group.first.map { (key, $0) } : nil })
    }

    func target(_ panel: LibraryFilterPanel, _ value: String) -> LibraryTagSortTarget? {
        switch panel {
        case .SetIn:
            let key = libraryTagKey(value)
            return locations[key] ?? tags[key] ?? countries[value]
        case .When: return tags[libraryTagKey(value)] ?? periods[value]
        case .Tag: return tags[libraryTagKey(value)]
        default: return nil
        }
    }
}
