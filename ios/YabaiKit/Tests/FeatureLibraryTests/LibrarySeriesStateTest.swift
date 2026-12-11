import CoreModel
import Testing

@testable import FeatureLibrary

struct LibrarySeriesStateTest {
  @Test("index groups only kavita and keeps grimmory items separate")
  func indexKeepsSelectionsSeparate() throws {
    let kavita = issue(.KAVITA)
    let grimmory = issue(.GRIMMORY)
    let index = try LibrarySourceIndex.build(libraries: [], items: [kavita, grimmory])
    let selections: ModelOrderedMap<SourceType, String> = [
      .KAVITA: "lib::series",
    ]
    #expect(index.sourceItems(selectedSource: .KAVITA, selectedSeriesKeys: selections) == [kavita])
    #expect(index.sourceItems(selectedSource: .GRIMMORY, selectedSeriesKeys: selections) == [grimmory])
    #expect(index.issueGroupsFor(.KAVITA) == ["lib::series": [kavita]])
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
      let seriesKind = source == .KAVITA ? "series:bGliOjpzZXJpZXM" : "root"
      #expect(
        try computer.compute(input).libraryBrowseContextKey
          == "\(prefix):\(seriesKind):\(browseSuffix)")
    }
  }
  @Test("equal selection maps reuse cached state but the kavita selection still keys grimmory state")
  func selectionCache() throws {
    let computer = LibraryDerivedStateComputer()
    let input = LibraryDerivedStateInput(
      selectedSource: .GRIMMORY, libraries: [], items: [issue(.GRIMMORY)],
      selectedSeriesKeys: [.KAVITA: "lib::series"])
    let first = try computer.compute(input)
    var equal = input
    equal.selectedSeriesKeys = ModelOrderedMap(input.selectedSeriesKeys.map { ($0.key, $0.value) })
    #expect(try computer.compute(equal) == first)
    #expect(computer.derivedStateCacheHits == 1)
    var different = input
    different.selectedSeriesKeys[.KAVITA] = nil
    let other = try computer.compute(different)
    #expect(computer.derivedStateCacheHits == 1)
    #expect(other == first)
  }
  @Test("Swift keyed selection equality uses UTF-16 values and ignores map insertion order")
  func literalSelectionCacheKeys() throws {
    let computer = LibraryDerivedStateComputer()
    var input = LibraryDerivedStateInput(
      selectedSource: .KAVITA, libraries: [], items: [],
      selectedSeriesKeys: [.KAVITA: "series", .GRIMMORY: "é"])
    let first = try computer.compute(input)
    input.selectedSeriesKeys = [.GRIMMORY: "é", .KAVITA: "series"]
    #expect(try computer.compute(input) == first)
    #expect(computer.derivedStateCacheHits == 1)
    input.selectedSeriesKeys[.GRIMMORY] = "e\u{301}"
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
