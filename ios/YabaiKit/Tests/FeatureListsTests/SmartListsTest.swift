import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct SmartListsTest {
  @Test("a smart list's filters come back as they were saved") func filterRoundtrip() throws {
    let filter = SmartListFilter(
      sourceType: .KAVITA,
      filters: LibraryFilterState(
        formats: [.CBZ], libraries: ["kavita:library:2"], readingStatuses: [.NOT_STARTED],
        pages: LibraryPageRange(max: 60, includeUnknown: true),
        genres: ["Science fiction", "a,b=c\nd"]))
    #expect(try decodeSmartListFilter(filter.encode()) == filter)
    #expect(try decodeSmartListFilter("not a filter") == nil)
  }
  @Test("a list saved from filters picks what they did, from that library only, newest first")
  func oldFilter() throws {
    func book(_ id: String, _ source: SourceType, _ pages: Int, _ added: Int64) -> ReadableItem {
      ReadableItem(
        id: id, sourceType: source, libraryId: "lib", title: id, format: .CBZ,
        pageCount: pages, addedAtEpochMillis: added)
    }
    let all = [
      book("short-new", .KAVITA, 40, 30), book("short-old", .KAVITA, 50, 10),
      book("long", .KAVITA, 400, 20), book("short-read", .KAVITA, 30, 40),
      book("elsewhere", .GRIMMORY, 20, 50),
    ]
    let smart = try savedFilters(.KAVITA, .init(readingStatuses: [.NOT_STARTED], pages: .init(max: 60)))
    let progress: ModelStringMap<ItemProgressSummary> = [
      "short-read": ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
    ]
    let resolved = try single([smart].withSmartBooks(all, progress, onDevice: []))
    #expect(resolved.sortedEntries().map(\.itemId) == ["short-new", "short-old"])
    #expect(resolved.tileCaption(progress) == "Updates itself · 2")
  }
  @Test("rules pick from every source, in the list's order, as many as it keeps") func allSources()
    throws
  {
    func tagged(_ id: String, _ source: SourceType, _ year: Int, _ tags: [String]) -> ReadableItem {
      ReadableItem(
        id: id, sourceType: source, libraryId: "lib", title: id, format: .EPUB,
        publishedYear: year, bookMetadata: BookMetadata(tags: tags))
    }
    let all = [
      tagged("kavita-old", .KAVITA, 1850, ["Russia"]),
      tagged("grimmory-new", .GRIMMORY, 1990, ["russia", "Space"]),
      tagged("local-mid", .LOCAL, 1920, ["Russia"]),
      tagged("elsewhere", .GRIMMORY, 1900, ["France"]),
    ]
    let smart = testList("list:smart", name: "Russia", kind: .Smart).copy {
      $0.order = .Published
      $0.smart = SmartListSpec(
        rules: ListRules(rules: [ListRule(field: .Tag, operator: .AnyOf, values: ["Russia"])]),
        limit: 2)
    }
    let resolved = try single([smart].withSmartBooks(all, [:], onDevice: []))
    #expect(resolved.sortedEntries().map(\.itemId) == ["kavita-old", "local-mid"])
  }
  @Test("a smart list's text keeps its rules and how many") func rulesRoundtrip() throws {
    let spec = SmartListSpec(
      rules: ListRules(
        matchAll: false, rules: [ListRule(field: .Pages, operator: .Under, high: 500)],
        groups: [
          ListRuleGroup(
            matchAll: true,
            rules: [ListRule(field: .Tag, operator: .AllOf, values: ["Russia", "19th century"])])
        ]), limit: 25)
    #expect(try decodeSmartListSpec(spec.encode()) == spec)
    #expect(try decodeSmartListSpec("not a list") == nil)
  }
  @Test("a smart list saved from Filters keeps its picks beside its rules") func picks() throws {
    let picks = SmartListFilter(
      sourceType: .GRIMMORY,
      filters: LibraryFilterState(
        readingStatuses: [.NOT_STARTED],
        pages: LibraryPageRange(min: 100, max: 400, includeUnknown: false),
        genres: ["Fantasy", "Horror"], places: ["Russia"], times: ["1800s"], moods: ["Dark"]))
    let spec = SmartListSpec(
      rules: ListRules(rules: [
        ListRule(field: .Genre, operator: .AnyOf, values: ["Fantasy", "Horror"])
      ]), filter: picks)
    #expect(try decodeSmartListSpec(spec.encode()) == spec)
    #expect(try decodeListRules(spec.encode()) == spec.rules)
  }
  @Test func nestedRulesExcludeBeforeOrderingAndLimiting() throws {
    func tagged(_ id: String, _ year: Int, _ tags: [String]) -> ReadableItem {
      ReadableItem(id: id, sourceType: .LOCAL, libraryId: "lib", title: id, format: .EPUB,
                   publishedYear: year, bookMetadata: BookMetadata(tags: tags))
    }
    let pool = [
      tagged("recent", 2020, ["travel"]), tagged("excluded", 1900, ["travel", "archive"]),
      tagged("older", 1950, ["nature"]), tagged("both", 1990, ["travel", "nature"]),
    ]
    let context = listRuleContext([:], [], nowEpochMillis: 0)
    let include = ["travel", "nature"].map { ListRule(field: .Tag, operator: .AnyOf, values: [$0]) }
    func results(_ all: Bool, _ exclude: String, _ limit: Int?) throws -> [String] {
      let rules = ListRules(
        matchAll: true, rules: [.init(field: .Tag, operator: .NoneOf, values: [exclude])],
        groups: [.init(matchAll: all, rules: include)])
      return try smartListEntries(rules, pool, context, .Published, limit).map(\.itemId)
    }
    #expect(try results(false, "archive", 2) == ["older", "both"])
    #expect(try results(true, "archive", nil) == ["both"])
    #expect(try results(true, "nature", nil).isEmpty)
  }
}

func savedFilters(_ source: SourceType, _ filters: LibraryFilterState) throws -> UserList {
  let spec = try decodeSmartListSpec(SmartListFilter(sourceType: source, filters: filters).encode())
  return testList("list:smart", name: "Short reads", kind: .Smart).copy {
    $0.order = .DateAdded
    $0.smart = spec
  }
}

extension SmartListsTest {
  @Test func onlyOpenedIsNotStartedAndLastScreenIsFinished() throws {
    let items = ["opened", "half", "last screen"].map {
      ReadableItem(id: $0, sourceType: .LOCAL, libraryId: "lib", title: $0, format: .CBZ,
                   pageCount: 20, addedAtEpochMillis: 1)
    }
    let progress: ModelStringMap<ItemProgressSummary> = [
      "opened": .init(label: "", fraction: 0.004, lastReadAtEpochMillis: 1),
      "half": .init(label: "", fraction: 0.5, lastReadAtEpochMillis: 1),
      "last screen": .init(label: "", fraction: 0.9995, lastReadAtEpochMillis: 1)]
    for (status, expected) in [(LibraryReadingStatus.NOT_STARTED, "opened"), (.IN_PROGRESS, "half"), (.FINISHED, "last screen")] {
      let smart = try savedFilters(.LOCAL, .init(readingStatuses: [status]))
      let result = try single([smart].withSmartBooks(items, progress, onDevice: []))
      #expect(result.entries.map(\.itemId) == [expected])
    }
  }
}
