import CoreModel

extension LibraryFilterPanel {
  internal func selectedCount(filterState: LibraryFilterState) -> Int {
    switch self {
    case .Format: filterState.formats.count
    case .Library: filterState.libraries.count
    case .Location: filterState.fileLocations.count
    case .ReadingStatus: filterState.readingStatuses.count
    case .Pages: filterState.pages == nil ? 0 : 1
    case .Author: filterState.authors.count
    case .Series: filterState.series.count
    case .Publisher: filterState.publishers.count
    case .Genre: filterState.genres.count
    case .Tag: filterState.tags.count
    case .Language: filterState.languages.count
    case .SetIn: filterState.places.count
    case .When: filterState.times.count
    case .Mood: filterState.moods.count
    }
  }
  internal func isEnabled(
    filterState: LibraryFilterState, filterFacets: LibraryFilterFacets,
    libraryTitlesById: ModelStringMap<String>
  ) -> Bool {
    switch self {
    case .Format: !filterFacets.formats.isEmpty || !filterState.formats.isEmpty
    case .Library:
      !libraryTitlesById.isEmpty
        && (!filterFacets.libraries.isEmpty || !filterState.libraries.isEmpty)
    case .Location: !filterFacets.fileLocations.isEmpty || !filterState.fileLocations.isEmpty
    case .ReadingStatus: true
    case .Pages: filterFacets.pages.hasKnownLengths || filterState.pages != nil
    case .Author: !filterFacets.authors.isEmpty || !filterState.authors.isEmpty
    case .Series: !filterFacets.series.isEmpty || !filterState.series.isEmpty
    case .Publisher: !filterFacets.publishers.isEmpty || !filterState.publishers.isEmpty
    case .Genre: !filterFacets.genres.isEmpty || !filterState.genres.isEmpty
    case .Tag: !filterFacets.tags.isEmpty || !filterState.tags.isEmpty
    case .Language: !filterFacets.languages.isEmpty || !filterState.languages.isEmpty
    case .SetIn: !filterFacets.places.isEmpty || !filterState.places.isEmpty
    case .When: !filterFacets.times.isEmpty || !filterState.times.isEmpty
    case .Mood: !filterFacets.moods.isEmpty || !filterState.moods.isEmpty
    }
  }
  internal func offersChoice(filterState: LibraryFilterState, filterFacets: LibraryFilterFacets)
    -> Bool
  {
    if selectedCount(filterState: filterState) > 0 { return true }
    switch self {
    case .Library: return filterFacets.libraries.count > 1
    case .Format: return filterFacets.formats.count > 1
    case .Location: return filterFacets.fileLocations.count > 1
    case .Language: return distinctBy(filterFacets.languages) { textKey(rootLower($0)) }.count > 1
    default: return true
    }
  }
}
