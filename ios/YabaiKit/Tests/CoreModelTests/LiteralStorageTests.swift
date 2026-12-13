import CoreModel
import Testing

struct LiteralStorageTests {
  @Test func hashMatchesUTF16ArrayStorageAndValuesFollowInsertion() {
    let keys = ["b", "é", "e\u{301}", "📚", "İ", "a", "", "kavita:chapter:10004"]
    var map = ModelStringMap<Int>()
    var legacy = ModelOrderedMap<[UInt16], Int>()
    var membership = ModelOrderedMap<[UInt16], Bool>()
    for (n, key) in keys.enumerated() {
      map[key] = n
      legacy[textKey(key)] = n
      membership[textKey(key)] = true
    }
    #expect(map.values == Array(keys.indices))
    let ab: ModelStringMap<Int> = ["é": 1, "e\u{301}": 1]
    let ba: ModelStringMap<Int> = ["e\u{301}": 1, "é": 1]
    #expect(ab == ba)
    #expect(!ab.hasSameKeyOrder(as: ba))
    #expect(map.hashValue == legacy.hashValue)
    #expect(ModelStringSet(keys).hashValue == membership.hashValue)
    #expect(map["é"] != map["e\u{301}"])
    let merged = ModelStringMap([("b", 1), ("a", 3), ("b", 4)], uniquingKeysWith: { $0 - $1 })
    #expect(merged.values == [-3, 3])
  }
}

extension LiteralStorageTests {
  @Test func groupingKeepsDirectItemsAndFirstSpellingAcrossIssueMetadata() throws {
    let a = ReadableItem(
      id: "a", sourceType: .KAVITA, libraryId: "L", remoteFileType: "9", title: "First",
      format: .CBZ, addedAtEpochMillis: 10, publishedYear: 2020,
      bookMetadata: .init(publishers: [" Print "], genres: ["Sci-fi"]),
      comicMetadata: .init(series: "Night", publishers: ["print", "Z"], genres: [" sci-FI "],
                           tags: ["A", "B"], locations: ["Rome"]))
    let b = a.copy {
      $0.id = "b"
      $0.addedAtEpochMillis = 20
      $0.publishedYear = 2017
      $0.comicMetadata?.tags = ["b", "C", "a"]
      $0.comicMetadata?.languages = [" de ", "DE"]
    }
    let container = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "L::9", issues: [a, b])
    let grouping = try deriveSeriesGrouping(sourceType: .KAVITA, items: [a, container, b])
    #expect(grouping.rootItems == [container, container])
    #expect(grouping.issuesBySeriesKey["L::9"] == [a, b])
    #expect(container.addedAtEpochMillis == 20 && container.publishedYear == 2017)
    let combined = [a, b].aggregateFacetMetadata()
    #expect(container.comicMetadata?.publishers == combined.publishers)
    #expect(container.comicMetadata?.genres == combined.genres)
    #expect(container.comicMetadata?.tags == ["A", "B", "C"])
    #expect(container.comicMetadata?.languages == ["de"])
    #expect(container.comicMetadata?.locations == ["Rome"])
  }
}
