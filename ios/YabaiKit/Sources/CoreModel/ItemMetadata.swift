// Port of ItemMetadata.kt. Keep behavior aligned with Android.
import Foundation

public struct BookMetadata: Hashable, Sendable, ModelCopying {
  public var author: String?
  public var authors: [String]
  public var seriesName: String?
  public var publishers: [String]
  public var genres: [String]
  public var tags: [String]
  public var languages: [String]
  public var moods: [String]
  public var shelves: [String]

  public init(
    author: String? = nil,
    authors: [String] = [],
    seriesName: String? = nil,
    publishers: [String] = [],
    genres: [String] = [],
    tags: [String] = [],
    languages: [String] = [],
    moods: [String] = [],
    shelves: [String] = []
  ) {
    self.author = author
    self.authors = authors
    self.seriesName = seriesName
    self.publishers = publishers
    self.genres = genres
    self.tags = tags
    self.languages = languages
    self.moods = moods
    self.shelves = shelves
  }
}

public struct ComicMetadata: Hashable, Sendable, ModelCopying {
  public var series: String?
  public var issueTitle: String?
  public var volume: String?
  public var issueNumber: String?
  public var writers: [String]
  public var pencillers: [String]
  public var publishers: [String]
  public var genres: [String]
  public var tags: [String]
  public var languages: [String]
  public var locations: [String]

  public init(
    series: String? = nil,
    issueTitle: String? = nil,
    volume: String? = nil,
    issueNumber: String? = nil,
    writers: [String] = [],
    pencillers: [String] = [],
    publishers: [String] = [],
    genres: [String] = [],
    tags: [String] = [],
    languages: [String] = [],
    locations: [String] = []
  ) {
    self.series = series
    self.issueTitle = issueTitle
    self.volume = volume
    self.issueNumber = issueNumber
    self.writers = writers
    self.pencillers = pencillers
    self.publishers = publishers
    self.genres = genres
    self.tags = tags
    self.languages = languages
    self.locations = locations
  }
}

public struct ReadableItemFacetMetadata: Hashable, Sendable, ModelCopying {
  public var authors: [String]
  public var writers: [String]
  public var pencillers: [String]
  public var series: [String]
  public var publishers: [String]
  public var genres: [String]
  public var tags: [String]
  public var languages: [String]
  public var moods: [String]
  public var shelves: [String]
  public var locations: [String]

  public init(
    authors: [String] = [],
    writers: [String] = [],
    pencillers: [String] = [],
    series: [String] = [],
    publishers: [String] = [],
    genres: [String] = [],
    tags: [String] = [],
    languages: [String] = [],
    moods: [String] = [],
    shelves: [String] = [],
    locations: [String] = []
  ) {
    self.authors = authors
    self.writers = writers
    self.pencillers = pencillers
    self.series = series
    self.publishers = publishers
    self.genres = genres
    self.tags = tags
    self.languages = languages
    self.moods = moods
    self.shelves = shelves
    self.locations = locations
  }
}

func normalizedMetadataValues(_ values: [String?]) -> [String] {
  guard !values.isEmpty else { return [] }
  if values.count == 1 { return values.compactMap { nonempty($0.map(trimmed)) } }
  var result: [String] = []
  var seen = ModelStringSet()
  for case let raw? in values {
    let value = trimmed(raw)
    guard !value.isEmpty else { continue }
    if let last = result.last, textEquals(last, value) { continue }
    if seen.insert(rootLower(value)) { result.append(value) }
  }
  return result
}
extension BookMetadata {
  public func primaryAuthor() -> String? { normalizedAuthors().first }
  public func normalizedAuthors() -> [String] {
    normalizedMetadataValues([author] + authors.map(Optional.some))
  }
}
extension ReadableItem {
  public func facetMetadata() -> ReadableItemFacetMetadata {
    ReadableItemFacetMetadata(
      authors: bookMetadata?.normalizedAuthors() ?? [],
      writers: normalizedMetadataValues(comicMetadata?.writers ?? []),
      pencillers: normalizedMetadataValues(comicMetadata?.pencillers ?? []),
      series: normalizedMetadataValues([comicMetadata?.series, bookMetadata?.seriesName]),
      publishers: normalizedMetadataValues(
        (bookMetadata?.publishers ?? []) + (comicMetadata?.publishers ?? [])),
      genres: normalizedMetadataValues(
        (bookMetadata?.genres ?? []) + (comicMetadata?.genres ?? [])),
      tags: normalizedMetadataValues((bookMetadata?.tags ?? []) + (comicMetadata?.tags ?? [])),
      languages: normalizedMetadataValues(
        (bookMetadata?.languages ?? []) + (comicMetadata?.languages ?? [])),
      moods: normalizedMetadataValues(bookMetadata?.moods ?? []),
      shelves: normalizedMetadataValues(bookMetadata?.shelves ?? []),
      locations: normalizedMetadataValues(comicMetadata?.locations ?? []))
  }
}
extension Collection where Element == ReadableItem {
  public func aggregateFacetMetadata() -> ReadableItemFacetMetadata {
    let facets = map { $0.facetMetadata() }
    func values(_ key: KeyPath<ReadableItemFacetMetadata, [String]>) -> [String] {
      normalizedMetadataValues(facets.flatMap { $0[keyPath: key] })
    }
    return ReadableItemFacetMetadata(
      authors: values(\.authors), writers: values(\.writers), pencillers: values(\.pencillers),
      series: values(\.series), publishers: values(\.publishers), genres: values(\.genres),
      tags: values(\.tags),
      languages: values(\.languages), locations: values(\.locations))
  }
}

extension BookMetadata {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.author.map(textKey) == rhs.author.map(textKey)
      && lhs.authors.map(textKey) == rhs.authors.map(textKey)
      && lhs.seriesName.map(textKey) == rhs.seriesName.map(textKey)
      && lhs.publishers.map(textKey) == rhs.publishers.map(textKey)
      && lhs.genres.map(textKey) == rhs.genres.map(textKey)
      && lhs.tags.map(textKey) == rhs.tags.map(textKey)
      && lhs.languages.map(textKey) == rhs.languages.map(textKey)
      && lhs.moods.map(textKey) == rhs.moods.map(textKey)
      && lhs.shelves.map(textKey) == rhs.shelves.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.author.map(textKey))
    hasher.combine(self.authors.map(textKey))
    hasher.combine(self.seriesName.map(textKey))
    hasher.combine(self.publishers.map(textKey))
    hasher.combine(self.genres.map(textKey))
    hasher.combine(self.tags.map(textKey))
    hasher.combine(self.languages.map(textKey))
    hasher.combine(self.moods.map(textKey))
    hasher.combine(self.shelves.map(textKey))
  }
}
extension ComicMetadata {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.series.map(textKey) == rhs.series.map(textKey)
      && lhs.issueTitle.map(textKey) == rhs.issueTitle.map(textKey)
      && lhs.volume.map(textKey) == rhs.volume.map(textKey)
      && lhs.issueNumber.map(textKey) == rhs.issueNumber.map(textKey)
      && lhs.writers.map(textKey) == rhs.writers.map(textKey)
      && lhs.pencillers.map(textKey) == rhs.pencillers.map(textKey)
      && lhs.publishers.map(textKey) == rhs.publishers.map(textKey)
      && lhs.genres.map(textKey) == rhs.genres.map(textKey)
      && lhs.tags.map(textKey) == rhs.tags.map(textKey)
      && lhs.languages.map(textKey) == rhs.languages.map(textKey)
      && lhs.locations.map(textKey) == rhs.locations.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.series.map(textKey))
    hasher.combine(self.issueTitle.map(textKey))
    hasher.combine(self.volume.map(textKey))
    hasher.combine(self.issueNumber.map(textKey))
    hasher.combine(self.writers.map(textKey))
    hasher.combine(self.pencillers.map(textKey))
    hasher.combine(self.publishers.map(textKey))
    hasher.combine(self.genres.map(textKey))
    hasher.combine(self.tags.map(textKey))
    hasher.combine(self.languages.map(textKey))
    hasher.combine(self.locations.map(textKey))
  }
}
extension ReadableItemFacetMetadata {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.authors.map(textKey) == rhs.authors.map(textKey)
      && lhs.writers.map(textKey) == rhs.writers.map(textKey)
      && lhs.pencillers.map(textKey) == rhs.pencillers.map(textKey)
      && lhs.series.map(textKey) == rhs.series.map(textKey)
      && lhs.publishers.map(textKey) == rhs.publishers.map(textKey)
      && lhs.genres.map(textKey) == rhs.genres.map(textKey)
      && lhs.tags.map(textKey) == rhs.tags.map(textKey)
      && lhs.languages.map(textKey) == rhs.languages.map(textKey)
      && lhs.moods.map(textKey) == rhs.moods.map(textKey)
      && lhs.shelves.map(textKey) == rhs.shelves.map(textKey)
      && lhs.locations.map(textKey) == rhs.locations.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.authors.map(textKey))
    hasher.combine(self.writers.map(textKey))
    hasher.combine(self.pencillers.map(textKey))
    hasher.combine(self.series.map(textKey))
    hasher.combine(self.publishers.map(textKey))
    hasher.combine(self.genres.map(textKey))
    hasher.combine(self.tags.map(textKey))
    hasher.combine(self.languages.map(textKey))
    hasher.combine(self.moods.map(textKey))
    hasher.combine(self.shelves.map(textKey))
    hasher.combine(self.locations.map(textKey))
  }
}
