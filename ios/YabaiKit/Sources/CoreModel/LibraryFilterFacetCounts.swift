// Port of LibraryFilterFacetCounts.kt. Keep behavior aligned with Android.
import Foundation

public struct LibraryFilterFacetCounts: Hashable, Sendable, ModelCopying {
  public var formats: ModelOrderedMap<FormatType, Int>
  public var fileLocations: ModelOrderedMap<LibraryFileLocation, Int>
  public var readingStatuses: ModelOrderedMap<LibraryReadingStatus, Int>
  public var libraries: ModelStringMap<Int>
  public var authors: ModelStringMap<Int>
  public var series: ModelStringMap<Int>
  public var publishers: ModelStringMap<Int>
  public var genres: ModelStringMap<Int>
  public var tags: ModelStringMap<Int>
  public var languages: ModelStringMap<Int>
  public var places: ModelStringMap<Int>
  public var times: ModelStringMap<Int>
  public var moods: ModelStringMap<Int>
  public var views: ModelOrderedMap<LibraryView, Int>

  public init(
    formats: ModelOrderedMap<FormatType, Int> = [:],
    fileLocations: ModelOrderedMap<LibraryFileLocation, Int> = [:],
    readingStatuses: ModelOrderedMap<LibraryReadingStatus, Int> = [:],
    libraries: ModelStringMap<Int> = [:],
    authors: ModelStringMap<Int> = [:],
    series: ModelStringMap<Int> = [:],
    publishers: ModelStringMap<Int> = [:],
    genres: ModelStringMap<Int> = [:],
    tags: ModelStringMap<Int> = [:],
    languages: ModelStringMap<Int> = [:],
    places: ModelStringMap<Int> = [:],
    times: ModelStringMap<Int> = [:],
    moods: ModelStringMap<Int> = [:],
    views: ModelOrderedMap<LibraryView, Int> = [:]
  ) {
    self.formats = formats
    self.fileLocations = fileLocations
    self.readingStatuses = readingStatuses
    self.libraries = libraries
    self.authors = authors
    self.series = series
    self.publishers = publishers
    self.genres = genres
    self.tags = tags
    self.languages = languages
    self.places = places
    self.times = times
    self.moods = moods
    self.views = views
  }
}
extension LibraryFilterFacetCounts {
  public var isEmpty: Bool {
    formats.isEmpty && fileLocations.isEmpty && readingStatuses.isEmpty && libraries.isEmpty
      && authors.isEmpty && series.isEmpty && publishers.isEmpty && genres.isEmpty && tags.isEmpty
      && languages.isEmpty && places.isEmpty && times.isEmpty && moods.isEmpty
  }
  public func countOf(_ panel: LibraryFilterPanel, _ value: String) -> Int {
    let counts: ModelStringMap<Int>
    switch panel {
    case .Library: counts = libraries
    case .Author: counts = authors
    case .Series: counts = series
    case .Publisher: counts = publishers
    case .Genre: counts = genres
    case .Tag: counts = tags
    case .Language: counts = languages
    case .SetIn: counts = places
    case .When: counts = times
    case .Mood: counts = moods
    default: return 0
    }
    return counts[rootLower(value)] ?? 0
  }
}
struct TextFacetTally {
  let values: [String]
  let counts: ModelStringMap<Int>
}
func tallyTextFacet<T>(_ items: [T], valuesOf: (T) -> [String]) -> TextFacetTally
{
  var values: [String] = []
  var seen = Set<[UInt16]>()
  var counts: ModelStringMap<Int> = [:]
  for item in items {
    let candidates = valuesOf(item)
    if candidates.isEmpty { continue }
    seen.removeAll(keepingCapacity: true)
    for value in candidates {
      let key = rootLower(value)
      if candidates.count > 1 && !seen.insert(textKey(key)).inserted { continue }
      if counts[key] == nil { values.append(value) }
      counts[key, default: 0] += 1
    }
  }
  return TextFacetTally(values: values, counts: counts)
}
func tallyEnumFacet<T: Hashable & Sendable & CaseIterable>(
  _ items: [ReadableItem], domain: [T], valueOf: (ReadableItem) -> T?
) -> ModelOrderedMap<T, Int> {
  var counts: ModelOrderedMap<T, Int> = [:]
  let present = Set(domain)
  for value in T.allCases where present.contains(value) { counts[value] = 0 }
  for item in items { if let value = valueOf(item) { counts[value, default: 0] += 1 } }
  return counts
}

extension LibraryFilterFacetCounts {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.formats == rhs.formats
      && lhs.fileLocations == rhs.fileLocations
      && lhs.readingStatuses == rhs.readingStatuses
      && lhs.libraries == rhs.libraries
      && lhs.authors == rhs.authors
      && lhs.series == rhs.series
      && lhs.publishers == rhs.publishers
      && lhs.genres == rhs.genres
      && lhs.tags == rhs.tags
      && lhs.languages == rhs.languages
      && lhs.places == rhs.places
      && lhs.times == rhs.times
      && lhs.moods == rhs.moods
      && lhs.views == rhs.views
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.formats)
    hasher.combine(self.fileLocations)
    hasher.combine(self.readingStatuses)
    hasher.combine(self.libraries)
    hasher.combine(self.authors)
    hasher.combine(self.series)
    hasher.combine(self.publishers)
    hasher.combine(self.genres)
    hasher.combine(self.tags)
    hasher.combine(self.languages)
    hasher.combine(self.places)
    hasher.combine(self.times)
    hasher.combine(self.moods)
    hasher.combine(views)
  }
}
