// Test-only wire adapters for IosFixtureWriterTest.recordValue and wireValue.
// Fields are explicit; no Codable synthesis or model equality can hide dropped output fields.
import Foundation
@testable import CoreModel

extension SourceType: FixtureEnum {}
extension FormatType: FixtureEnum {}
extension ReadableItemKind: FixtureEnum {}
extension LocatorType: FixtureEnum {}
extension SyncState: FixtureEnum {}
extension LibraryContentType: FixtureEnum {}
extension JournalReadingEventType: FixtureEnum {}
extension JournalPeriod: FixtureEnum {}
extension JournalMediaType: FixtureEnum {}
extension JournalFacetType: FixtureEnum {}
extension LibraryTagKind: FixtureEnum {}
extension LibraryPlaceRegion: FixtureEnum {}
extension LibraryFileLocation: FixtureEnum {}
extension LibraryReadingStatus: FixtureEnum {}
extension LibrarySortMode: FixtureEnum {}
extension LibraryFilterPanel: FixtureEnum {}
extension LibraryFilterGroup: FixtureEnum {}
extension ListRuleSection: FixtureEnum {}
extension ListRuleValues: FixtureEnum {}
extension ListRuleOperator: FixtureEnum {}
extension ListRuleField: FixtureEnum {}
extension ListRuleTimeUnit: FixtureEnum {}
extension LibraryTagField: FixtureEnum {}
extension LibrarySearchMatchSource: FixtureEnum {}
extension LibraryBrowseRow: FixtureEnum {}
extension SourceConnectivityState: FixtureEnum {}
extension LibraryFacetDimension: FixtureEnum {}

extension ReadableItem: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ReadableItem")
    self.init(
      id: try fixture.value("id", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      remoteId: try fixture.value("remoteId", String?.self),
      isLocalImport: try fixture.value("isLocalImport", Bool.self),
      remoteFileId: try fixture.value("remoteFileId", String?.self),
      remoteFileType: try fixture.value("remoteFileType", String?.self),
      title: try fixture.value("title", String.self),
      format: try fixture.value("format", FormatType.self),
      kind: try fixture.value("kind", ReadableItemKind.self),
      pageCount: try fixture.value("pageCount", Int?.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      seriesCoverUrl: try fixture.value("seriesCoverUrl", String?.self),
      description: try fixture.value("description", String?.self),
      addedAtEpochMillis: try fixture.value("addedAtEpochMillis", Int64?.self),
      publishedYear: try fixture.value("publishedYear", Int?.self),
      issueCount: try fixture.value("issueCount", Int?.self),
      bookMetadata: try fixture.value("bookMetadata", BookMetadata?.self),
      comicMetadata: try fixture.value("comicMetadata", ComicMetadata?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ReadableItem", [
      ("id", self.id.fixtureJSON),
      ("sourceType", self.sourceType.fixtureJSON),
      ("libraryId", self.libraryId.fixtureJSON),
      ("remoteId", self.remoteId.fixtureJSON),
      ("isLocalImport", self.isLocalImport.fixtureJSON),
      ("remoteFileId", self.remoteFileId.fixtureJSON),
      ("remoteFileType", self.remoteFileType.fixtureJSON),
      ("title", self.title.fixtureJSON),
      ("format", self.format.fixtureJSON),
      ("kind", self.kind.fixtureJSON),
      ("pageCount", self.pageCount.fixtureJSON),
      ("coverUrl", self.coverUrl.fixtureJSON),
      ("seriesCoverUrl", self.seriesCoverUrl.fixtureJSON),
      ("description", self.description.fixtureJSON),
      ("addedAtEpochMillis", self.addedAtEpochMillis.fixtureJSON),
      ("publishedYear", self.publishedYear.fixtureJSON),
      ("issueCount", self.issueCount.fixtureJSON),
      ("bookMetadata", self.bookMetadata.fixtureJSON),
      ("comicMetadata", self.comicMetadata.fixtureJSON)
    ])
  }
}

extension BookMetadata: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("BookMetadata")
    self.init(
      author: try fixture.value("author", String?.self),
      authors: try fixture.value("authors", [String].self),
      seriesName: try fixture.value("seriesName", String?.self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      moods: try fixture.value("moods", [String].self),
      shelves: try fixture.value("shelves", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("BookMetadata", [
      ("author", self.author.fixtureJSON),
      ("authors", self.authors.fixtureJSON),
      ("seriesName", self.seriesName.fixtureJSON),
      ("publishers", self.publishers.fixtureJSON),
      ("genres", self.genres.fixtureJSON),
      ("tags", self.tags.fixtureJSON),
      ("languages", self.languages.fixtureJSON),
      ("moods", self.moods.fixtureJSON),
      ("shelves", self.shelves.fixtureJSON)
    ])
  }
}

extension ComicMetadata: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ComicMetadata")
    self.init(
      series: try fixture.value("series", String?.self),
      issueTitle: try fixture.value("issueTitle", String?.self),
      volume: try fixture.value("volume", String?.self),
      issueNumber: try fixture.value("issueNumber", String?.self),
      writers: try fixture.value("writers", [String].self),
      pencillers: try fixture.value("pencillers", [String].self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      locations: try fixture.value("locations", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ComicMetadata", [
      ("series", self.series.fixtureJSON),
      ("issueTitle", self.issueTitle.fixtureJSON),
      ("volume", self.volume.fixtureJSON),
      ("issueNumber", self.issueNumber.fixtureJSON),
      ("writers", self.writers.fixtureJSON),
      ("pencillers", self.pencillers.fixtureJSON),
      ("publishers", self.publishers.fixtureJSON),
      ("genres", self.genres.fixtureJSON),
      ("tags", self.tags.fixtureJSON),
      ("languages", self.languages.fixtureJSON),
      ("locations", self.locations.fixtureJSON)
    ])
  }
}

extension ReadableItemFacetMetadata: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ReadableItemFacetMetadata")
    self.init(
      authors: try fixture.value("authors", [String].self),
      writers: try fixture.value("writers", [String].self),
      pencillers: try fixture.value("pencillers", [String].self),
      series: try fixture.value("series", [String].self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      moods: try fixture.value("moods", [String].self),
      shelves: try fixture.value("shelves", [String].self),
      locations: try fixture.value("locations", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ReadableItemFacetMetadata", [
      ("authors", self.authors.fixtureJSON),
      ("writers", self.writers.fixtureJSON),
      ("pencillers", self.pencillers.fixtureJSON),
      ("series", self.series.fixtureJSON),
      ("publishers", self.publishers.fixtureJSON),
      ("genres", self.genres.fixtureJSON),
      ("tags", self.tags.fixtureJSON),
      ("languages", self.languages.fixtureJSON),
      ("moods", self.moods.fixtureJSON),
      ("shelves", self.shelves.fixtureJSON),
      ("locations", self.locations.fixtureJSON)
    ])
  }
}

extension LibraryAlphabetBucket: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryAlphabetBucket")
    self.init(
      firstChar: try fixture.value("firstChar", String?.self),
      count: try fixture.value("count", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryAlphabetBucket", [
      ("firstChar", self.firstChar.fixtureJSON),
      ("count", self.count.fixtureJSON)
    ])
  }
}

extension LibraryAlphabetSection: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryAlphabetSection")
    self.init(
      letter: try fixture.value("letter", String.self),
      itemOffset: try fixture.value("itemOffset", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryAlphabetSection", [
      ("letter", self.letter.fixtureJSON),
      ("itemOffset", self.itemOffset.fixtureJSON)
    ])
  }
}

extension LibraryBrowseChip: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryBrowseChip")
    self.init(
      row: try fixture.value("row", LibraryBrowseRow.self),
      value: try fixture.value("value", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryBrowseChip", [
      ("row", self.row.fixtureJSON),
      ("value", self.value.fixtureJSON)
    ])
  }
}

extension LibraryFilterState: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryFilterState")
    self.init(
      formats: try fixture.value("formats", ModelOrderedSet<FormatType>.self),
      libraries: try fixture.value("libraries", ModelStringSet.self),
      fileLocations: try fixture.value("fileLocations", ModelOrderedSet<LibraryFileLocation>.self),
      readingStatuses: try fixture.value("readingStatuses", ModelOrderedSet<LibraryReadingStatus>.self),
      pages: try fixture.value("pages", LibraryPageRange?.self),
      authors: try fixture.value("authors", ModelStringSet.self),
      series: try fixture.value("series", ModelStringSet.self),
      publishers: try fixture.value("publishers", ModelStringSet.self),
      genres: try fixture.value("genres", ModelStringSet.self),
      tags: try fixture.value("tags", ModelStringSet.self),
      languages: try fixture.value("languages", ModelStringSet.self),
      places: try fixture.value("places", ModelStringSet.self),
      times: try fixture.value("times", ModelStringSet.self),
      moods: try fixture.value("moods", ModelStringSet.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryFilterState", [
      ("formats", self.formats.fixtureJSON),
      ("libraries", self.libraries.fixtureJSON),
      ("fileLocations", self.fileLocations.fixtureJSON),
      ("readingStatuses", self.readingStatuses.fixtureJSON),
      ("pages", self.pages.fixtureJSON),
      ("authors", self.authors.fixtureJSON),
      ("series", self.series.fixtureJSON),
      ("publishers", self.publishers.fixtureJSON),
      ("genres", self.genres.fixtureJSON),
      ("tags", self.tags.fixtureJSON),
      ("languages", self.languages.fixtureJSON),
      ("places", self.places.fixtureJSON),
      ("times", self.times.fixtureJSON),
      ("moods", self.moods.fixtureJSON)
    ])
  }
}

extension LibraryFilterFacets: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryFilterFacets")
    self.init(
      formats: try fixture.value("formats", [FormatType].self),
      libraries: try fixture.value("libraries", [String].self),
      fileLocations: try fixture.value("fileLocations", [LibraryFileLocation].self),
      authors: try fixture.value("authors", [String].self),
      series: try fixture.value("series", [String].self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      places: try fixture.value("places", [String].self),
      times: try fixture.value("times", [String].self),
      moods: try fixture.value("moods", [String].self),
      counts: try fixture.value("counts", LibraryFilterFacetCounts.self),
      pages: try fixture.value("pages", LibraryPageHistogram.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryFilterFacets", [
      ("formats", self.formats.fixtureJSON),
      ("libraries", self.libraries.fixtureJSON),
      ("fileLocations", self.fileLocations.fixtureJSON),
      ("authors", self.authors.fixtureJSON),
      ("series", self.series.fixtureJSON),
      ("publishers", self.publishers.fixtureJSON),
      ("genres", self.genres.fixtureJSON),
      ("tags", self.tags.fixtureJSON),
      ("languages", self.languages.fixtureJSON),
      ("places", self.places.fixtureJSON),
      ("times", self.times.fixtureJSON),
      ("moods", self.moods.fixtureJSON),
      ("counts", self.counts.fixtureJSON),
      ("pages", self.pages.fixtureJSON)
    ])
  }
}

extension LibraryFilterFacetCounts: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryFilterFacetCounts")
    self.init(
      formats: try fixture.value("formats", ModelOrderedMap<FormatType, Int>.self),
      fileLocations: try fixture.value("fileLocations", ModelOrderedMap<LibraryFileLocation, Int>.self),
      readingStatuses: try fixture.value("readingStatuses", ModelOrderedMap<LibraryReadingStatus, Int>.self),
      libraries: try fixture.value("libraries", ModelStringMap<Int>.self),
      authors: try fixture.value("authors", ModelStringMap<Int>.self),
      series: try fixture.value("series", ModelStringMap<Int>.self),
      publishers: try fixture.value("publishers", ModelStringMap<Int>.self),
      genres: try fixture.value("genres", ModelStringMap<Int>.self),
      tags: try fixture.value("tags", ModelStringMap<Int>.self),
      languages: try fixture.value("languages", ModelStringMap<Int>.self),
      places: try fixture.value("places", ModelStringMap<Int>.self),
      times: try fixture.value("times", ModelStringMap<Int>.self),
      moods: try fixture.value("moods", ModelStringMap<Int>.self),
      views: try fixture.value("views", ModelOrderedMap<LibraryView, Int>.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryFilterFacetCounts", [
      ("formats", self.formats.fixtureJSON),
      ("fileLocations", self.fileLocations.fixtureJSON),
      ("readingStatuses", self.readingStatuses.fixtureJSON),
      ("libraries", self.libraries.keySortedFixtureJSON),
      ("authors", self.authors.keySortedFixtureJSON),
      ("series", self.series.keySortedFixtureJSON),
      ("publishers", self.publishers.keySortedFixtureJSON),
      ("genres", self.genres.keySortedFixtureJSON),
      ("tags", self.tags.keySortedFixtureJSON),
      ("languages", self.languages.keySortedFixtureJSON),
      ("places", self.places.keySortedFixtureJSON),
      ("times", self.times.keySortedFixtureJSON),
      ("moods", self.moods.keySortedFixtureJSON),
      ("views", views.fixtureJSON)
    ])
  }
}

// The Kotlin text counts come from a HashMap with no defined order; both sides write them sorted by UTF-16 key.
extension ModelStringMap where Value: FixtureValue {
  var keySortedFixtureJSON: FixtureJSON {
    let sorted = keys.sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }
    return .object([("entries", .array(sorted.compactMap { key in
      self[key].map { .object([("key", key.fixtureJSON), ("value", $0.fixtureJSON)]) }
    }))])
  }
}

extension LibraryPageRange: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryPageRange")
    self.init(
      min: try fixture.value("min", Int?.self),
      max: try fixture.value("max", Int?.self),
      includeUnknown: try fixture.value("includeUnknown", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryPageRange", [
      ("min", self.min.fixtureJSON),
      ("max", self.max.fixtureJSON),
      ("includeUnknown", self.includeUnknown.fixtureJSON)
    ])
  }
}

extension LibraryPageHistogram: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryPageHistogram")
    self.init(
      bars: try fixture.value("bars", [Int].self),
      unknown: try fixture.value("unknown", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryPageHistogram", [
      ("bars", self.bars.fixtureJSON),
      ("unknown", self.unknown.fixtureJSON)
    ])
  }
}

extension LibraryTagChoice: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryTagChoice")
    self.init(
      kind: try fixture.value("kind", LibraryTagKind.self),
      region: try fixture.value("region", LibraryPlaceRegion?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryTagChoice", [
      ("kind", self.kind.fixtureJSON),
      ("region", self.region.fixtureJSON)
    ])
  }
}

extension LibraryTagSortChange: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryTagSortChange")
    self.init(
      field: try fixture.value("field", LibraryTagField.self),
      name: try fixture.value("name", String.self),
      choice: try fixture.value("choice", LibraryTagChoice.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryTagSortChange", [
      ("field", self.field.fixtureJSON),
      ("name", self.name.fixtureJSON),
      ("choice", self.choice.fixtureJSON)
    ])
  }
}

extension LibraryTagSorting: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryTagSorting")
    self.init(
      tags: try fixture.value("tags", ModelStringMap<LibraryTagChoice>.self),
      locationRegions: try fixture.value("locationRegions", ModelStringMap<LibraryPlaceRegion>.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryTagSorting", [
      ("tags", self.tags.fixtureJSON),
      ("locationRegions", self.locationRegions.fixtureJSON)
    ])
  }
}

extension LibraryTagEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryTagEntry")
    self.init(
      field: try fixture.value("field", LibraryTagField.self),
      name: try fixture.value("name", String.self),
      count: try fixture.value("count", Int.self),
      choice: try fixture.value("choice", LibraryTagChoice?.self),
      guess: try fixture.value("guess", LibraryTagChoice?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryTagEntry", [
      ("field", self.field.fixtureJSON),
      ("name", self.name.fixtureJSON),
      ("count", self.count.fixtureJSON),
      ("choice", self.choice.fixtureJSON),
      ("guess", self.guess.fixtureJSON)
    ])
  }
}

extension LibraryEraSlot: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryEraSlot")
    self.init(
      label: try fixture.value("label", String.self),
      order: try fixture.value("order", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryEraSlot", [
      ("label", self.label.fixtureJSON),
      ("order", self.order.fixtureJSON)
    ])
  }
}

extension LibraryRootFacetEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryRootFacetEntry")
    self.init(
      dimension: try fixture.value("dimension", LibraryFacetDimension.self),
      value: try fixture.value("value", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryRootFacetEntry", [
      ("dimension", self.dimension.fixtureJSON),
      ("value", self.value.fixtureJSON)
    ])
  }
}

extension LibrarySeriesGrouping: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibrarySeriesGrouping")
    self.init(
      rootItems: try fixture.value("rootItems", [ReadableItem].self),
      issuesBySeriesKey: try fixture.value("issuesBySeriesKey", ModelStringMap<[ReadableItem]>.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibrarySeriesGrouping", [
      ("rootItems", self.rootItems.fixtureJSON),
      ("issuesBySeriesKey", self.issuesBySeriesKey.fixtureJSON)
    ])
  }
}

extension LibraryGridRoot: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibraryGridRoot")
    self.init(
      root: try fixture.value("root", ReadableItem.self),
      memberItemIds: try fixture.value("memberItemIds", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibraryGridRoot", [
      ("root", self.root.fixtureJSON),
      ("memberItemIds", self.memberItemIds.fixtureJSON)
    ])
  }
}

extension LibrarySearchSnippet: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibrarySearchSnippet")
    self.init(
      text: try fixture.value("text", String.self),
      matches: try fixture.value("matches", [Range<Int>].self),
      source: try fixture.value("source", LibrarySearchMatchSource.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibrarySearchSnippet", [
      ("text", self.text.fixtureJSON),
      ("matches", self.matches.fixtureJSON),
      ("source", self.source.fixtureJSON)
    ])
  }
}

extension LibrarySearchTagSuggestion: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("LibrarySearchTagSuggestion")
    self.init(
      chip: try fixture.value("chip", LibraryBrowseChip.self),
      count: try fixture.value("count", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("LibrarySearchTagSuggestion", [
      ("chip", self.chip.fixtureJSON),
      ("count", self.count.fixtureJSON)
    ])
  }
}

extension ListRule: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ListRule")
    self.init(
      field: try fixture.value("field", ListRuleField.self),
      operator: try fixture.value("operator", ListRuleOperator.self),
      values: try fixture.value("values", [String].self),
      low: try fixture.value("low", Int?.self),
      high: try fixture.value("high", Int?.self),
      unit: try fixture.value("unit", ListRuleTimeUnit?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ListRule", [
      ("field", self.field.fixtureJSON),
      ("operator", self.`operator`.fixtureJSON),
      ("values", self.values.fixtureJSON),
      ("low", self.low.fixtureJSON),
      ("high", self.high.fixtureJSON),
      ("unit", self.unit.fixtureJSON)
    ])
  }
}

extension ListRuleGroup: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ListRuleGroup")
    self.init(
      matchAll: try fixture.value("matchAll", Bool.self),
      rules: try fixture.value("rules", [ListRule].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ListRuleGroup", [
      ("matchAll", self.matchAll.fixtureJSON),
      ("rules", self.rules.fixtureJSON)
    ])
  }
}

extension ListRules: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ListRules")
    self.init(
      matchAll: try fixture.value("matchAll", Bool.self),
      rules: try fixture.value("rules", [ListRule].self),
      groups: try fixture.value("groups", [ListRuleGroup].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ListRules", [
      ("matchAll", self.matchAll.fixtureJSON),
      ("rules", self.rules.fixtureJSON),
      ("groups", self.groups.fixtureJSON)
    ])
  }
}

extension JournalReadingEvent: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalReadingEvent")
    self.init(
      id: try fixture.value("id", String.self),
      itemId: try fixture.value("itemId", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      itemTitle: try fixture.value("itemTitle", String.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      itemKind: try fixture.value("itemKind", ReadableItemKind.self),
      format: try fixture.value("format", FormatType.self),
      eventType: try fixture.value("eventType", JournalReadingEventType.self),
      fromPercent: try fixture.value("fromPercent", Double?.self),
      toPercent: try fixture.value("toPercent", Double?.self),
      fromPage: try fixture.value("fromPage", Int?.self),
      toPage: try fixture.value("toPage", Int?.self),
      pageCount: try fixture.value("pageCount", Int?.self),
      occurredAtEpochMillis: try fixture.value("occurredAtEpochMillis", Int64.self),
      remoteEventId: try fixture.value("remoteEventId", String?.self),
      remoteUpdatedAtEpochMillis: try fixture.value("remoteUpdatedAtEpochMillis", Int64?.self),
      syncState: try fixture.value("syncState", SyncState.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalReadingEvent", [
      ("id", self.id.fixtureJSON),
      ("itemId", self.itemId.fixtureJSON),
      ("sourceType", self.sourceType.fixtureJSON),
      ("libraryId", self.libraryId.fixtureJSON),
      ("itemTitle", self.itemTitle.fixtureJSON),
      ("coverUrl", self.coverUrl.fixtureJSON),
      ("itemKind", self.itemKind.fixtureJSON),
      ("format", self.format.fixtureJSON),
      ("eventType", self.eventType.fixtureJSON),
      ("fromPercent", self.fromPercent.fixtureJSON),
      ("toPercent", self.toPercent.fixtureJSON),
      ("fromPage", self.fromPage.fixtureJSON),
      ("toPage", self.toPage.fixtureJSON),
      ("pageCount", self.pageCount.fixtureJSON),
      ("occurredAtEpochMillis", self.occurredAtEpochMillis.fixtureJSON),
      ("remoteEventId", self.remoteEventId.fixtureJSON),
      ("remoteUpdatedAtEpochMillis", self.remoteUpdatedAtEpochMillis.fixtureJSON),
      ("syncState", self.syncState.fixtureJSON)
    ])
  }
}

extension JournalReadingSession: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalReadingSession")
    self.init(
      id: try fixture.value("id", String.self),
      itemId: try fixture.value("itemId", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      itemTitle: try fixture.value("itemTitle", String.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      itemKind: try fixture.value("itemKind", ReadableItemKind.self),
      format: try fixture.value("format", FormatType.self),
      mediaType: try fixture.value("mediaType", JournalMediaType.self),
      startedAtEpochMillis: try fixture.value("startedAtEpochMillis", Int64.self),
      endedAtEpochMillis: try fixture.value("endedAtEpochMillis", Int64.self),
      durationMillis: try fixture.value("durationMillis", Int64.self),
      fromPercent: try fixture.value("fromPercent", Double?.self),
      toPercent: try fixture.value("toPercent", Double?.self),
      fromPage: try fixture.value("fromPage", Int?.self),
      toPage: try fixture.value("toPage", Int?.self),
      pageCount: try fixture.value("pageCount", Int?.self),
      remoteSessionId: try fixture.value("remoteSessionId", String?.self),
      remoteUpdatedAtEpochMillis: try fixture.value("remoteUpdatedAtEpochMillis", Int64?.self),
      syncState: try fixture.value("syncState", SyncState.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalReadingSession", [
      ("id", self.id.fixtureJSON),
      ("itemId", self.itemId.fixtureJSON),
      ("sourceType", self.sourceType.fixtureJSON),
      ("libraryId", self.libraryId.fixtureJSON),
      ("itemTitle", self.itemTitle.fixtureJSON),
      ("coverUrl", self.coverUrl.fixtureJSON),
      ("itemKind", self.itemKind.fixtureJSON),
      ("format", self.format.fixtureJSON),
      ("mediaType", self.mediaType.fixtureJSON),
      ("startedAtEpochMillis", self.startedAtEpochMillis.fixtureJSON),
      ("endedAtEpochMillis", self.endedAtEpochMillis.fixtureJSON),
      ("durationMillis", self.durationMillis.fixtureJSON),
      ("fromPercent", self.fromPercent.fixtureJSON),
      ("toPercent", self.toPercent.fixtureJSON),
      ("fromPage", self.fromPage.fixtureJSON),
      ("toPage", self.toPage.fixtureJSON),
      ("pageCount", self.pageCount.fixtureJSON),
      ("remoteSessionId", self.remoteSessionId.fixtureJSON),
      ("remoteUpdatedAtEpochMillis", self.remoteUpdatedAtEpochMillis.fixtureJSON),
      ("syncState", self.syncState.fixtureJSON)
    ])
  }
}

extension ItemJournalEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ItemJournalEntry")
    self.init(
      itemId: try fixture.value("itemId", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      itemTitle: try fixture.value("itemTitle", String.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      itemKind: try fixture.value("itemKind", ReadableItemKind.self),
      format: try fixture.value("format", FormatType.self),
      rating: try fixture.value("rating", Int?.self),
      reviewText: try fixture.value("reviewText", String.self),
      reviewedAtEpochMillis: try fixture.value("reviewedAtEpochMillis", Int64?.self),
      updatedAtEpochMillis: try fixture.value("updatedAtEpochMillis", Int64.self),
      remoteEntryId: try fixture.value("remoteEntryId", String?.self),
      remoteReviewNoteId: try fixture.value("remoteReviewNoteId", String?.self),
      remoteUpdatedAtEpochMillis: try fixture.value("remoteUpdatedAtEpochMillis", Int64?.self),
      syncState: try fixture.value("syncState", SyncState.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("ItemJournalEntry", [
      ("itemId", self.itemId.fixtureJSON),
      ("sourceType", self.sourceType.fixtureJSON),
      ("libraryId", self.libraryId.fixtureJSON),
      ("itemTitle", self.itemTitle.fixtureJSON),
      ("coverUrl", self.coverUrl.fixtureJSON),
      ("itemKind", self.itemKind.fixtureJSON),
      ("format", self.format.fixtureJSON),
      ("rating", self.rating.fixtureJSON),
      ("reviewText", self.reviewText.fixtureJSON),
      ("reviewedAtEpochMillis", self.reviewedAtEpochMillis.fixtureJSON),
      ("updatedAtEpochMillis", self.updatedAtEpochMillis.fixtureJSON),
      ("remoteEntryId", self.remoteEntryId.fixtureJSON),
      ("remoteReviewNoteId", self.remoteReviewNoteId.fixtureJSON),
      ("remoteUpdatedAtEpochMillis", self.remoteUpdatedAtEpochMillis.fixtureJSON),
      ("syncState", self.syncState.fixtureJSON)
    ])
  }
}

extension JournalItemRef: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalItemRef")
    self.init(
      itemId: try fixture.value("itemId", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      itemTitle: try fixture.value("itemTitle", String.self),
      itemPrimaryText: try fixture.value("itemPrimaryText", String?.self),
      itemSecondaryText: try fixture.value("itemSecondaryText", String?.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      itemKind: try fixture.value("itemKind", ReadableItemKind.self),
      format: try fixture.value("format", FormatType.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalItemRef", [
      ("itemId", self.itemId.fixtureJSON),
      ("sourceType", self.sourceType.fixtureJSON),
      ("libraryId", self.libraryId.fixtureJSON),
      ("itemTitle", self.itemTitle.fixtureJSON),
      ("itemPrimaryText", self.itemPrimaryText.fixtureJSON),
      ("itemSecondaryText", self.itemSecondaryText.fixtureJSON),
      ("coverUrl", self.coverUrl.fixtureJSON),
      ("itemKind", self.itemKind.fixtureJSON),
      ("format", self.format.fixtureJSON)
    ])
  }
}

extension JournalStats: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalStats")
    self.init(
      booksFinished: try fixture.value("booksFinished", Int.self),
      comicsFinished: try fixture.value("comicsFinished", Int.self),
      pagesRead: try fixture.value("pagesRead", Int.self),
      bookPagesRead: try fixture.value("bookPagesRead", Int.self),
      comicPagesRead: try fixture.value("comicPagesRead", Int.self),
      readingTimeMillis: try fixture.value("readingTimeMillis", Int64.self),
      bookReadingTimeMillis: try fixture.value("bookReadingTimeMillis", Int64.self),
      comicReadingTimeMillis: try fixture.value("comicReadingTimeMillis", Int64.self),
      activeDays: try fixture.value("activeDays", Int.self),
      bookActiveDays: try fixture.value("bookActiveDays", Int.self),
      comicActiveDays: try fixture.value("comicActiveDays", Int.self),
      sourceCounts: try fixture.value("sourceCounts", ModelOrderedMap<SourceType, Int>.self),
      formatCounts: try fixture.value("formatCounts", ModelOrderedMap<FormatType, Int>.self),
      ratingCountsByMediaType: try fixture.value("ratingCountsByMediaType", ModelOrderedMap<JournalMediaType, ModelOrderedMap<Int, Int>>.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalStats", [
      ("booksFinished", self.booksFinished.fixtureJSON),
      ("comicsFinished", self.comicsFinished.fixtureJSON),
      ("pagesRead", self.pagesRead.fixtureJSON),
      ("bookPagesRead", self.bookPagesRead.fixtureJSON),
      ("comicPagesRead", self.comicPagesRead.fixtureJSON),
      ("readingTimeMillis", self.readingTimeMillis.fixtureJSON),
      ("bookReadingTimeMillis", self.bookReadingTimeMillis.fixtureJSON),
      ("comicReadingTimeMillis", self.comicReadingTimeMillis.fixtureJSON),
      ("activeDays", self.activeDays.fixtureJSON),
      ("bookActiveDays", self.bookActiveDays.fixtureJSON),
      ("comicActiveDays", self.comicActiveDays.fixtureJSON),
      ("sourceCounts", self.sourceCounts.fixtureJSON),
      ("formatCounts", self.formatCounts.fixtureJSON),
      ("ratingCountsByMediaType", self.ratingCountsByMediaType.fixtureJSON)
    ])
  }
}

extension JournalItemSummary: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalItemSummary")
    self.init(
      item: try fixture.value("item", JournalItemRef.self),
      events: try fixture.value("events", [JournalReadingEvent].self),
      sessions: try fixture.value("sessions", [JournalReadingSession].self),
      catalogItem: try fixture.value("catalogItem", ReadableItem?.self),
      entry: try fixture.value("entry", ItemJournalEntry?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalItemSummary", [
      ("item", self.item.fixtureJSON),
      ("events", self.events.fixtureJSON),
      ("sessions", self.sessions.fixtureJSON),
      ("catalogItem", self.catalogItem.fixtureJSON),
      ("entry", self.entry.fixtureJSON)
    ])
  }
}

extension JournalFacetRow: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalFacetRow")
    self.init(
      label: try fixture.value("label", String.self),
      itemIds: try fixture.value("itemIds", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalFacetRow", [
      ("label", self.label.fixtureJSON),
      ("itemIds", self.itemIds.fixtureJSON)
    ])
  }
}

extension JournalSnapshot: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("JournalSnapshot")
    self.init(
      events: try fixture.value("events", [JournalReadingEvent].self),
      sessions: try fixture.value("sessions", [JournalReadingSession].self),
      entries: try fixture.value("entries", [ItemJournalEntry].self),
      itemSummaries: try fixture.value("itemSummaries", [JournalItemSummary].self),
      monthStats: try fixture.value("monthStats", JournalStats.self),
      yearStats: try fixture.value("yearStats", JournalStats.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record("JournalSnapshot", [
      ("events", self.events.fixtureJSON),
      ("sessions", self.sessions.fixtureJSON),
      ("entries", self.entries.fixtureJSON),
      ("itemSummaries", self.itemSummaries.fixtureJSON),
      ("monthStats", self.monthStats.fixtureJSON),
      ("yearStats", self.yearStats.fixtureJSON)
    ])
  }
}
