import CoreModel

// Keep the short lists in first-seen order, but always use the latest counts and long lists.
struct LibraryFilterOffered {
    private var values = LibraryFilterFacets()
    private var ranked = false
    private var shown = Set<LibraryFilterPanel>()

    mutating func sections(_ panels: [LibraryFilterPanel], now: [LibraryFilterPanel]) -> [LibraryFilterPanel] {
        shown.formUnion(now)
        return panels.filter(shown.contains)
    }

    mutating func steady(_ facets: LibraryFilterFacets) -> LibraryFilterFacets {
        let counts = facets.counts
        var languages = ModelStringMap<Int>()
        for code in facets.languages {
            languages[rootLower(libraryLanguageName(code)), default: 0] += counts.countOf(.Language, code)
        }
        func plusNew(_ previous: [String], _ next: [String], books: (String) -> Int) -> [String] {
            let known = ModelStringSet(previous.map(rootLower))
            let candidates = ranked ? next.filter { !known.contains(rootLower($0)) } : previous + next
            let sorted = candidates.sorted { a, b in
                let left = books(a), right = books(b)
                return left == right ? textLess(rootLower(a), rootLower(b)) : left > right
            }
            return distinctBy(ranked ? previous + sorted : sorted) { textKey(rootLower($0)) }
        }
        var result = facets
        result.libraries = plusNew(values.libraries, facets.libraries) { counts.countOf(.Library, $0) }
        result.formats = Array(ModelOrderedSet(values.formats + facets.formats))
        result.fileLocations = Array(ModelOrderedSet(values.fileLocations + facets.fileLocations))
        result.languages = plusNew(values.languages, facets.languages) { languages[rootLower(libraryLanguageName($0))] ?? 0 }
        result.moods = plusNew(values.moods, facets.moods) { counts.countOf(.Mood, $0) }
        ranked = ranked || !counts.isEmpty
        values = result
        return result
    }
}

struct LibraryFilterLanguages {
    private let codes: ModelStringMap<[String]>
    private var picked: ModelStringMap<[String]>
    let facets: LibraryFilterFacets
    let state: LibraryFilterState

    static func grouped(_ values: [String]) -> ModelStringMap<[String]> {
        var groups = ModelStringMap<[String]>()
        for value in values {
            groups[rootLower(libraryLanguageName(value)), default: []].append(value)
        }
        return groups
    }

    init(_ raw: LibraryFilterFacets, _ original: LibraryFilterState) {
        codes = Self.grouped(raw.languages)
        picked = Self.grouped(Array(original.languages))
        func names(_ values: [String]) -> [String] {
            distinctBy(values.map { libraryLanguageName($0) }) { textKey(rootLower($0)) }
        }
        facets = raw.copy {
            $0.languages = names(raw.languages)
            $0.counts.languages = [:]
            for (code, count) in raw.counts.languages {
                $0.counts.languages[rootLower(libraryLanguageName(code)), default: 0] += count
            }
        }
        state = original.copy { $0.languages = ModelStringSet(names(Array(original.languages))) }
    }

    mutating func restore(_ changed: LibraryFilterState) -> LibraryFilterState {
        let restored = changed.copy {
            $0.languages = ModelStringSet(changed.languages.flatMap { name -> [String] in
                let key = rootLower(name)
                return picked[key] ?? codes[key] ?? [name]
            })
        }
        picked = Self.grouped(Array(restored.languages))
        return restored
    }
}
