// Port of LibraryFilters.kt. Keep behavior aligned with Android.
import Foundation

public enum LibraryFileLocation: String, CaseIterable, Sendable, Hashable {
  case SERVER, LOCAL
}

public enum LibraryReadingStatus: String, CaseIterable, Sendable, Hashable {
  case NOT_STARTED, IN_PROGRESS, FINISHED
}

public enum LibrarySortMode: String, CaseIterable, Sendable, Hashable {
  case DATE_ADDED, LAST_READ, AUTHOR, TITLE, SERIES, ISSUE_COUNT, PAGES
}

public struct LibraryFilterState: Hashable, Sendable, ModelCopying {
  public var formats: ModelOrderedSet<FormatType>
  public var libraries: ModelStringSet
  public var fileLocations: ModelOrderedSet<LibraryFileLocation>
  public var readingStatuses: ModelOrderedSet<LibraryReadingStatus>
  public var pages: LibraryPageRange?
  public var authors: ModelStringSet
  public var series: ModelStringSet
  public var publishers: ModelStringSet
  public var genres: ModelStringSet
  public var tags: ModelStringSet
  public var languages: ModelStringSet
  public var places: ModelStringSet
  public var times: ModelStringSet
  public var moods: ModelStringSet

  public init(
    formats: ModelOrderedSet<FormatType> = [],
    libraries: ModelStringSet = [],
    fileLocations: ModelOrderedSet<LibraryFileLocation> = [],
    readingStatuses: ModelOrderedSet<LibraryReadingStatus> = [],
    pages: LibraryPageRange? = nil,
    authors: ModelStringSet = [],
    series: ModelStringSet = [],
    publishers: ModelStringSet = [],
    genres: ModelStringSet = [],
    tags: ModelStringSet = [],
    languages: ModelStringSet = [],
    places: ModelStringSet = [],
    times: ModelStringSet = [],
    moods: ModelStringSet = []
  ) {
    self.formats = formats
    self.libraries = libraries
    self.fileLocations = fileLocations
    self.readingStatuses = readingStatuses
    self.pages = pages
    self.authors = authors
    self.series = series
    self.publishers = publishers
    self.genres = genres
    self.tags = tags
    self.languages = languages
    self.places = places
    self.times = times
    self.moods = moods
  }
}

public struct LibraryFilterFacets: Hashable, Sendable, ModelCopying {
  public var formats: [FormatType]
  public var libraries: [String]
  public var fileLocations: [LibraryFileLocation]
  public var authors: [String]
  public var series: [String]
  public var publishers: [String]
  public var genres: [String]
  public var tags: [String]
  public var languages: [String]
  public var places: [String]
  public var times: [String]
  public var moods: [String]
  public var counts: LibraryFilterFacetCounts
  public var pages: LibraryPageHistogram

  public init(
    formats: [FormatType] = [],
    libraries: [String] = [],
    fileLocations: [LibraryFileLocation] = [],
    authors: [String] = [],
    series: [String] = [],
    publishers: [String] = [],
    genres: [String] = [],
    tags: [String] = [],
    languages: [String] = [],
    places: [String] = [],
    times: [String] = [],
    moods: [String] = [],
    counts: LibraryFilterFacetCounts = LibraryFilterFacetCounts(),
    pages: LibraryPageHistogram = LibraryPageHistogram()
  ) {
    self.formats = formats
    self.libraries = libraries
    self.fileLocations = fileLocations
    self.authors = authors
    self.series = series
    self.publishers = publishers
    self.genres = genres
    self.tags = tags
    self.languages = languages
    self.places = places
    self.times = times
    self.moods = moods
    self.counts = counts
    self.pages = pages
  }
}

extension LibraryFilterState {
  public var isEmpty: Bool {
    formats.isEmpty && libraries.isEmpty && fileLocations.isEmpty && readingStatuses.isEmpty
      && pages == nil && authors.isEmpty && series.isEmpty && publishers.isEmpty && genres.isEmpty
      && tags.isEmpty && languages.isEmpty && places.isEmpty && times.isEmpty && moods.isEmpty
  }
  public func visibleInPanels(_ visiblePanels: some Sequence<LibraryFilterPanel>)
    -> LibraryFilterState
  {
    let panels = Set(visiblePanels)
    return LibraryFilterState(
      formats: panels.contains(.Format) ? formats : [],
      libraries: panels.contains(.Library) ? libraries : [],
      fileLocations: panels.contains(.Location) ? fileLocations : [],
      readingStatuses: panels.contains(.ReadingStatus) ? readingStatuses : [],
      pages: panels.contains(.Pages) ? pages : nil,
      authors: panels.contains(.Author) ? authors : [],
      series: panels.contains(.Series) ? series : [],
      publishers: panels.contains(.Publisher) ? publishers : [],
      genres: panels.contains(.Genre) ? genres : [], tags: panels.contains(.Tag) ? tags : [],
      languages: panels.contains(.Language) ? languages : [],
      places: panels.contains(.SetIn) ? places : [], times: panels.contains(.When) ? times : [],
      moods: panels.contains(.Mood) ? moods : [])
  }
  public func filteringBy(_ chip: LibraryBrowseChip) -> LibraryFilterState {
    copy { state in
      let only: ModelStringSet = [chip.value]
      switch chip.row {
      case .SET_IN: state.places = only
      case .WHEN: state.times = only
      case .ABOUT: state.tags = only
      case .GENRE: state.genres = only
      case .MOOD: state.moods = only
      case .READING:
        if let status = LibraryReadingStatus.allCases.first(where: {
          $0.libraryBrowseLabel == chip.value
        }) {
          state.readingStatuses = [status]
        }
      case .AUTHOR: state.authors = only
      case .SERIES: state.series = only
      case .PUBLISHER: state.publishers = only
      case .LANGUAGE: state.languages = only
      case .SHELF: break
      }
    }
  }
}
extension LibraryFilterFacets {
  public var isEmpty: Bool {
    formats.isEmpty && libraries.isEmpty && fileLocations.isEmpty && authors.isEmpty
      && series.isEmpty && publishers.isEmpty && genres.isEmpty && tags.isEmpty && languages.isEmpty
      && places.isEmpty && times.isEmpty && moods.isEmpty
  }
  public func withTagFacets(_ tagged: LibraryFilterFacets) -> LibraryFilterFacets {
    copy { result in
      result.tags = tagged.tags
      result.places = tagged.places
      result.times = tagged.times
      result.moods = tagged.moods
      result.counts.tags = tagged.counts.tags
      result.counts.places = tagged.counts.places
      result.counts.times = tagged.counts.times
      result.counts.moods = tagged.counts.moods
    }
  }
}
extension LibraryBrowseChip {
  public var filterPanel: LibraryFilterPanel? {
    switch row {
    case .SET_IN: .SetIn
    case .WHEN: .When
    case .ABOUT: .Tag
    case .GENRE: .Genre
    case .MOOD: .Mood
    case .READING: .ReadingStatus
    case .AUTHOR: .Author
    case .SERIES: .Series
    case .PUBLISHER: .Publisher
    case .LANGUAGE: .Language
    case .SHELF: nil
    }
  }
}
private func matches<T>(_ set: ModelOrderedSet<T>, _ value: T?) -> Bool {
  set.isEmpty || value.map { set.contains($0) } ?? false
}
private func matchesAny(_ set: ModelStringSet, _ values: [String]) -> Bool {
  set.isEmpty || values.contains { value in set.contains { textEquals($0, value) } }
}
extension ReadableItem {
  func fileLocation(_ downloadedRemoteItemIds: ModelStringSet) -> LibraryFileLocation {
    isLocalImport || downloadedRemoteItemIds.contains(id) ? .LOCAL : .SERVER
  }
  public func libraryAlphabetKey(_ sortMode: LibrarySortMode) -> String? {
    switch sortMode {
    case .DATE_ADDED, .LAST_READ, .ISSUE_COUNT, .PAGES: nil
    case .AUTHOR: facetMetadata().authors.first.map { $0.authorFacetKey() } ?? libraryDisplayLabel()
    case .TITLE: nonempty(trimmed(title))
    case .SERIES: facetMetadata().series.first ?? libraryPrimaryText()
    }
  }
  public func librarySortIndexKey(_ sortMode: LibrarySortMode) -> String? {
    switch sortMode {
    case .AUTHOR, .TITLE, .SERIES: rootLower(trimmed(libraryAlphabetKey(sortMode) ?? ""))
    default: nil
    }
  }
}
extension ReadableItemFacetMetadata {
  public func libraryFilterPlaces(_ tagKindOf: (String) -> LibraryTagKind) -> [String] {
    (tags.filter { tagKindOf($0) == .PLACE } + locations).flatMap { place in
      [place, libraryPlaceCountry(place)].compactMap { $0 }
    }
  }
  public func libraryFilterTimes(_ tagKindOf: (String) -> LibraryTagKind) -> [String] {
    tags.filter { tagKindOf($0) == .ERA }.map { libraryEraSlot($0)?.label ?? $0 }
  }
}
public func applyLibraryFilters(
  items: [ReadableItem], filters: LibraryFilterState, downloadedRemoteItemIds: ModelStringSet = [],
  readingStatusProvider: (ReadableItem) -> LibraryReadingStatus? = { _ in nil },
  pageCountProvider: (ReadableItem) -> Int? = { $0.libraryPageCount() }
) -> [ReadableItem] {
  if filters.isEmpty { return items }
  return items.filter { item in
    let f = item.facetMetadata()
    return matches(filters.formats, item.format) && matchesAny(filters.libraries, [item.libraryId])
      && matches(filters.fileLocations, item.fileLocation(downloadedRemoteItemIds))
      && matches(filters.readingStatuses, readingStatusProvider(item))
      && (filters.pages?.matches(pageCountProvider(item)) ?? true)
      && matchesAny(filters.authors, f.authors) && matchesAny(filters.series, f.series)
      && matchesAny(filters.publishers, f.publishers) && matchesAny(filters.genres, f.genres)
      && matchesAny(filters.tags, f.tags) && matchesAny(filters.languages, f.languages)
      && matchesAny(
        filters.places,
        (f.tags + f.locations).flatMap { [$0, libraryPlaceCountry($0)].compactMap { $0 } })
      && matchesAny(
        filters.times, f.tags.flatMap { [$0, libraryEraSlot($0)?.label].compactMap { $0 } })
      && matchesAny(filters.moods, f.moods)
  }
}
public typealias LibraryItemComparator = (ReadableItem, ReadableItem) -> Int
public func applyLibrarySearch(
  items: [ReadableItem], query: String, tieBreaker: LibraryItemComparator? = nil,
  preserveInputOrder: Bool = false
) -> [ReadableItem] {
  let tokens = words(normalizedSearchText(query))
  if tokens.isEmpty { return items }
  let phrase = tokens.joined(separator: " ")
  let matches = items.enumerated().compactMap { index, item in
    item.librarySearchRank(tokens, phrase).map { (index, item, $0) }
  }
  if preserveInputOrder { return matches.map { $0.1 } }
  return matches.sorted { a, b in
    if a.2 != b.2 { return a.2 < b.2 }
    let order =
      tieBreaker.map { $0(a.1, b.1) }
      ?? caseInsensitiveCompare(a.1.libraryDisplayLabel(), b.1.libraryDisplayLabel())
    return order == 0 ? a.0 < b.0 : order < 0
  }.map { $0.1 }
}
extension ReadableItem {
  fileprivate func librarySearchRank(_ tokens: [String], _ phrase: String) -> Int? {
    func normalize(_ values: [String?]) -> [String] {
      values.compactMap { $0 }.map(normalizedSearchText).filter { !trimmed($0).isEmpty }
    }
    let f = facetMetadata()
    let primary = normalize([
      title, libraryDisplayLabel(), libraryPrimaryText(), comicMetadata?.series,
      bookMetadata?.seriesName,
    ])
    let secondary = normalize(
      [librarySecondaryText(), comicMetadata?.issueTitle, bookMetadata?.primaryAuthor()]
        + f.authors.map(Optional.some))
    let metadata = normalize(
      [description, format.rawValue, comicMetadata?.volume, comicMetadata?.issueNumber]
        + (f.publishers + f.genres + f.tags + f.languages).map(Optional.some))
    if primary.contains(where: { textEquals($0, phrase) }) { return 0 }
    if primary.contains(where: { value in
      let w = words(value)
      guard tokens.count <= w.count else { return false }
      return (0...(w.count - tokens.count)).contains { start in
        zip(w[start...], tokens).allSatisfy { literalPrefix($0, $1) }
      }
    }) {
      return 1
    }
    for (rank, values) in [(2, primary), (3, secondary), (4, metadata)] {
      if values.contains(where: { value in tokens.allSatisfy { literalContains(value, $0) } }) {
        return rank
      }
    }
    return nil
  }
}
public func applyLibrarySort(
  items: [ReadableItem], sortMode: LibrarySortMode,
  lastReadAtEpochMillisByItemId: ModelStringMap<Int64> = [:],
  pageCountOf: (ReadableItem) -> Int? = { $0.libraryPageCount() }
) -> [ReadableItem] {
  items.enumerated().sorted { a, b in
    let left = a.element
    let right = b.element
    switch sortMode {
    case .DATE_ADDED:
      let x = left.addedAtEpochMillis ?? Int64.min
      let y = right.addedAtEpochMillis ?? Int64.min
      return x == y ? a.offset < b.offset : x > y
    case .LAST_READ:
      let x = lastReadAtEpochMillisByItemId[left.id] ?? Int64.min
      let y = lastReadAtEpochMillisByItemId[right.id] ?? Int64.min
      if x != y { return x > y }
    case .ISSUE_COUNT:
      let x = left.issueCount ?? Int(Int32.min)
      let y = right.issueCount ?? Int(Int32.min)
      if x != y { return x > y }
    case .PAGES:
      let x = pageCountOf(left)
      let y = pageCountOf(right)
      if x != y {
        if let x, let y { return x < y }
        return x != nil
      }
    case .AUTHOR, .TITLE, .SERIES:
      let order = caseInsensitiveCompare(
        left.libraryAlphabetKey(sortMode) ?? "", right.libraryAlphabetKey(sortMode) ?? "")
      if order != 0 { return order < 0 }
    }
    let order = caseInsensitiveCompare(left.title, right.title)
    return order == 0 ? a.offset < b.offset : order < 0
  }.map(\.element)
}
func enumOrder<T: CaseIterable & Hashable>(_ values: [T]) -> [T] {
  let present = Set(values)
  return T.allCases.filter { present.contains($0) }
}
private func authorOrder(_ values: [String]) -> [String] {
  distinctBy(values) { textKey(rootLower($0)) }.sorted { a, b in
    let left = rootLower(a.authorFacetKey())
    let right = rootLower(b.authorFacetKey())
    return textEquals(left, right) ? textLess(rootLower(a), rootLower(b)) : textLess(left, right)
  }
}
extension String {
  public func authorFacetKey() -> String {
    let tokens = words(trimmed(self))
    let particles: ModelStringSet = [
      "da", "de", "del", "der", "di", "du", "la", "le", "van", "von",
    ]
    if tokens.count >= 2, particles.contains(rootLower(tokens[tokens.count - 2])) {
      return tokens.suffix(2).joined(separator: " ")
    }
    return tokens.last ?? trimmed(self)
  }
}
public func buildLibraryFilterFacets(
  items: [ReadableItem], downloadedRemoteItemIds: ModelStringSet = []
) -> LibraryFilterFacets {
  let f = items.map { $0.facetMetadata() }
  return LibraryFilterFacets(
    formats: enumOrder(items.map(\.format)), libraries: distinctTextOrder(items.map(\.libraryId)),
    fileLocations: enumOrder(items.map { $0.fileLocation(downloadedRemoteItemIds) }),
    authors: authorOrder(f.flatMap(\.authors)),
    series: distinctTextOrder(f.flatMap(\.series)),
    publishers: distinctTextOrder(f.flatMap(\.publishers)),
    genres: distinctTextOrder(f.flatMap(\.genres)),
    tags: distinctTextOrder(f.flatMap(\.tags)), languages: distinctTextOrder(f.flatMap(\.languages))
  )
}

public func buildContextualLibraryFilterFacets(
  items: [ReadableItem], filters: LibraryFilterState, downloadedRemoteItemIds: ModelStringSet = [],
  readingStatusProvider: (ReadableItem) -> LibraryReadingStatus? = { _ in nil },
  pageCountProvider: (ReadableItem) -> Int? = { $0.libraryPageCount() },
  tagKindOf: (String) -> LibraryTagKind = { _ in .THEME }
) -> LibraryFilterFacets {
  func without(_ clear: (inout LibraryFilterState) -> Void) -> [ReadableItem] {
    applyLibraryFilters(
      items: items, filters: filters.copy(clear), downloadedRemoteItemIds: downloadedRemoteItemIds,
      readingStatusProvider: readingStatusProvider, pageCountProvider: pageCountProvider)
  }
  let formatItems = without { $0.formats = [] }
  let locationItems = without { $0.fileLocations = [] }
  let libraries = tallyTextFacet(without { $0.libraries = [] }) { [$0.libraryId] }
  let authors = tallyTextFacet(without { $0.authors = [] }) { $0.facetMetadata().authors }
  let series = tallyTextFacet(without { $0.series = [] }) { $0.facetMetadata().series }
  let publishers = tallyTextFacet(without { $0.publishers = [] }) { $0.facetMetadata().publishers }
  let genres = tallyTextFacet(without { $0.genres = [] }) { $0.facetMetadata().genres }
  let tags = tallyTextFacet(without { $0.tags = [] }) {
    $0.facetMetadata().tags.filter { tagKindOf($0) == .THEME }
  }
  let languages = tallyTextFacet(without { $0.languages = [] }) { $0.facetMetadata().languages }
  let places = tallyTextFacet(without { $0.places = [] }) {
    $0.facetMetadata().libraryFilterPlaces(tagKindOf)
  }
  let times = tallyTextFacet(without { $0.times = [] }) {
    $0.facetMetadata().libraryFilterTimes(tagKindOf)
  }
  let moods = tallyTextFacet(without { $0.moods = [] }) { $0.facetMetadata().moods }
  return LibraryFilterFacets(
    formats: enumOrder(formatItems.map(\.format)), libraries: distinctTextOrder(libraries.values),
    fileLocations: enumOrder(locationItems.map { $0.fileLocation(downloadedRemoteItemIds) }),
    authors: authorOrder(authors.values),
    series: distinctTextOrder(series.values), publishers: distinctTextOrder(publishers.values),
    genres: distinctTextOrder(genres.values),
    tags: distinctTextOrder(tags.values), languages: distinctTextOrder(languages.values),
    places: distinctTextOrder(places.values),
    times: distinctTextOrder(times.values), moods: distinctTextOrder(moods.values),
    counts: LibraryFilterFacetCounts(
      formats: tallyEnumFacet(formatItems, domain: items.map(\.format), valueOf: { $0.format }),
      fileLocations: tallyEnumFacet(
        locationItems, domain: items.map { $0.fileLocation(downloadedRemoteItemIds) },
        valueOf: { $0.fileLocation(downloadedRemoteItemIds) }),
      readingStatuses: tallyEnumFacet(
        without { $0.readingStatuses = [] }, domain: LibraryReadingStatus.allCases,
        valueOf: readingStatusProvider),
      libraries: libraries.counts, authors: authors.counts, series: series.counts,
      publishers: publishers.counts, genres: genres.counts,
      tags: tags.counts, languages: languages.counts, places: places.counts, times: times.counts,
      moods: moods.counts),
    pages: buildLibraryPageHistogram(without { $0.pages = nil }, pageCountOf: pageCountProvider))
}
public func buildLibraryTagFilterFacets(
  items: [ReadableItem], filters: LibraryFilterState, tagKindOf: (String) -> LibraryTagKind,
  downloadedRemoteItemIds: ModelStringSet = [],
  readingStatusProvider: (ReadableItem) -> LibraryReadingStatus? = { _ in nil },
  pageCountProvider: (ReadableItem) -> Int? = { $0.libraryPageCount() }
) -> LibraryFilterFacets {
  func tally(_ clear: (inout LibraryFilterState) -> Void, _ values: (ReadableItem) -> [String])
    -> TextFacetTally
  {
    tallyTextFacet(
      applyLibraryFilters(
        items: items, filters: filters.copy(clear),
        downloadedRemoteItemIds: downloadedRemoteItemIds,
        readingStatusProvider: readingStatusProvider, pageCountProvider: pageCountProvider),
      valuesOf: values)
  }
  let tags = tally({ $0.tags = [] }, { $0.facetMetadata().tags.filter { tagKindOf($0) == .THEME } })
  let places = tally({ $0.places = [] }, { $0.facetMetadata().libraryFilterPlaces(tagKindOf) })
  let times = tally({ $0.times = [] }, { $0.facetMetadata().libraryFilterTimes(tagKindOf) })
  let moods = tally({ $0.moods = [] }, { $0.facetMetadata().moods })
  return LibraryFilterFacets(
    tags: distinctTextOrder(tags.values), places: distinctTextOrder(places.values),
    times: distinctTextOrder(times.values), moods: distinctTextOrder(moods.values),
    counts: LibraryFilterFacetCounts(
      tags: tags.counts, places: places.counts, times: times.counts, moods: moods.counts))
}

extension LibraryFilterState {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.formats == rhs.formats
      && Set(lhs.libraries.map(textKey)) == Set(rhs.libraries.map(textKey))
      && lhs.fileLocations == rhs.fileLocations
      && lhs.readingStatuses == rhs.readingStatuses
      && lhs.pages == rhs.pages
      && Set(lhs.authors.map(textKey)) == Set(rhs.authors.map(textKey))
      && Set(lhs.series.map(textKey)) == Set(rhs.series.map(textKey))
      && Set(lhs.publishers.map(textKey)) == Set(rhs.publishers.map(textKey))
      && Set(lhs.genres.map(textKey)) == Set(rhs.genres.map(textKey))
      && Set(lhs.tags.map(textKey)) == Set(rhs.tags.map(textKey))
      && Set(lhs.languages.map(textKey)) == Set(rhs.languages.map(textKey))
      && Set(lhs.places.map(textKey)) == Set(rhs.places.map(textKey))
      && Set(lhs.times.map(textKey)) == Set(rhs.times.map(textKey))
      && Set(lhs.moods.map(textKey)) == Set(rhs.moods.map(textKey))
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.formats)
    hasher.combine(Set(self.libraries.map(textKey)))
    hasher.combine(self.fileLocations)
    hasher.combine(self.readingStatuses)
    hasher.combine(self.pages)
    hasher.combine(Set(self.authors.map(textKey)))
    hasher.combine(Set(self.series.map(textKey)))
    hasher.combine(Set(self.publishers.map(textKey)))
    hasher.combine(Set(self.genres.map(textKey)))
    hasher.combine(Set(self.tags.map(textKey)))
    hasher.combine(Set(self.languages.map(textKey)))
    hasher.combine(Set(self.places.map(textKey)))
    hasher.combine(Set(self.times.map(textKey)))
    hasher.combine(Set(self.moods.map(textKey)))
  }
}
extension LibraryFilterFacets {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.formats == rhs.formats
      && lhs.libraries.map(textKey) == rhs.libraries.map(textKey)
      && lhs.fileLocations == rhs.fileLocations
      && lhs.authors.map(textKey) == rhs.authors.map(textKey)
      && lhs.series.map(textKey) == rhs.series.map(textKey)
      && lhs.publishers.map(textKey) == rhs.publishers.map(textKey)
      && lhs.genres.map(textKey) == rhs.genres.map(textKey)
      && lhs.tags.map(textKey) == rhs.tags.map(textKey)
      && lhs.languages.map(textKey) == rhs.languages.map(textKey)
      && lhs.places.map(textKey) == rhs.places.map(textKey)
      && lhs.times.map(textKey) == rhs.times.map(textKey)
      && lhs.moods.map(textKey) == rhs.moods.map(textKey)
      && lhs.counts == rhs.counts
      && lhs.pages == rhs.pages
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.formats)
    hasher.combine(self.libraries.map(textKey))
    hasher.combine(self.fileLocations)
    hasher.combine(self.authors.map(textKey))
    hasher.combine(self.series.map(textKey))
    hasher.combine(self.publishers.map(textKey))
    hasher.combine(self.genres.map(textKey))
    hasher.combine(self.tags.map(textKey))
    hasher.combine(self.languages.map(textKey))
    hasher.combine(self.places.map(textKey))
    hasher.combine(self.times.map(textKey))
    hasher.combine(self.moods.map(textKey))
    hasher.combine(self.counts)
    hasher.combine(self.pages)
  }
}
