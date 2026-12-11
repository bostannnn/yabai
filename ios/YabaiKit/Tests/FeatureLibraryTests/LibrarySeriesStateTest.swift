import CoreModel
import Testing

@testable import FeatureLibrary

struct LibrarySeriesStateTest {
  @Test("index keeps both sources selections and issue maps separate")
  func indexKeepsSelectionsSeparate() throws {
    let kavita = issue(.KAVITA)
    let stump = issue(.STUMP)
    let index = try LibrarySourceIndex.build(libraries: [], items: [kavita, stump])
    let selections: ModelOrderedMap<SourceType, String> = [
      .KAVITA: "lib::series", .STUMP: "lib::series",
    ]
    #expect(index.sourceItems(selectedSource: .KAVITA, selectedSeriesKeys: selections) == [kavita])
    #expect(index.sourceItems(selectedSource: .STUMP, selectedSeriesKeys: selections) == [stump])
    #expect(index.issueGroupsFor(.KAVITA) == ["lib::series": [kavita]])
    #expect(index.issueGroupsFor(.STUMP) == ["lib::series": [stump]])
    #expect(index.issueGroupsFor(.GRIMMORY).isEmpty)
    #expect(index.issueGroupsFor(.LOCAL).isEmpty)
  }
  @Test("browse keys preserve all source prefixes and kavita only ordered scope")
  func browseKeys() throws {
    let computer = LibraryDerivedStateComputer()
    let scope = LibraryOrderedItemScope(key: "list", itemIds: [])
    for source in SourceType.allCases {
      var input = LibraryDerivedStateInput(
        selectedSource: source, libraries: [], items: [], selectedLibrarySortMode: .TITLE)
      let prefix = rootLower(source.rawValue)
      #expect(
        try computer.compute(input).libraryBrowseContextKey == "\(prefix):root:\(browseSuffix)")
      input.orderedItemScope = scope
      let scopeKind = source == .KAVITA ? "ordered:bGlzdA" : "root"
      #expect(
        try computer.compute(input).libraryBrowseContextKey
          == "\(prefix):\(scopeKind):\(browseSuffix)")
      input.selectedSeriesKeys = [source: "lib::series"]
      let seriesKind = source == .KAVITA || source == .STUMP ? "series:bGliOjpzZXJpZXM" : "root"
      #expect(
        try computer.compute(input).libraryBrowseContextKey
          == "\(prefix):\(seriesKind):\(browseSuffix)")
    }
  }
  @Test("equal selection maps reuse cached state but the other source selection still keys it")
  func selectionCache() throws {
    let computer = LibraryDerivedStateComputer()
    let input = LibraryDerivedStateInput(
      selectedSource: .KAVITA, libraries: [], items: [issue(.KAVITA)],
      selectedSeriesKeys: [.KAVITA: "lib::series", .STUMP: "other"])
    let first = try computer.compute(input)
    var equal = input
    equal.selectedSeriesKeys = ModelOrderedMap(input.selectedSeriesKeys.map { ($0.key, $0.value) })
    #expect(try computer.compute(equal) == first)
    #expect(computer.derivedStateCacheHits == 1)
    var different = input
    different.selectedSeriesKeys[.STUMP] = nil
    let other = try computer.compute(different)
    #expect(computer.derivedStateCacheHits == 1)
    #expect(other == first)
  }
  @Test("Swift keyed selection equality uses UTF-16 values and ignores map insertion order")
  func literalSelectionCacheKeys() throws {
    let computer = LibraryDerivedStateComputer()
    var input = LibraryDerivedStateInput(
      selectedSource: .KAVITA, libraries: [], items: [],
      selectedSeriesKeys: [.KAVITA: "series", .STUMP: "é"])
    let first = try computer.compute(input)
    input.selectedSeriesKeys = [.STUMP: "é", .KAVITA: "series"]
    #expect(try computer.compute(input) == first)
    #expect(computer.derivedStateCacheHits == 1)
    input.selectedSeriesKeys[.STUMP] = "e\u{301}"
    #expect(try computer.compute(input) == first)
    #expect(computer.derivedStateCacheHits == 1)
  }

}
private let browseSuffix =
  "query=|sort=TITLE|filters=formats=;libraries=;locations=;reading_statuses=;authors=;series=;publishers=;genres=;tags=;languages=;places=;times=;moods="
private func issue(_ source: SourceType) -> ReadableItem {
  ReadableItem(
    id: "\(source.rawValue):item", sourceType: source, libraryId: "lib", remoteFileType: "series",
    title: "Issue", format: .CBZ)
}
