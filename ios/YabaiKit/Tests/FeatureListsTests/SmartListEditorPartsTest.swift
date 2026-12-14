import CoreModel
import Testing

@testable import FeatureLists

struct SmartListEditorPartsTest {
  var context: ListRuleContext { listRuleContext([:], [], nowEpochMillis: 0) }
  var pool: [ReadableItem] {
    [
      book("a", 120, 1890, ["Russia"]), book("b", 640, 1869, ["Russia", "War"]),
      book("c", 90, 1925, ["France"]),
    ]
  }
  let russia = ListRule(field: .Tag, operator: .AnyOf, values: ["Russia"]),
    short = ListRule(field: .Pages, operator: .Under, high: 200),
    old = ListRule(field: .Published, operator: .Under, high: 1800)
  @Test("a rule reads in plain words after its field") func phrase() {
    #expect(
      ListRule(field: .Genre, operator: .AnyOf, values: ["Fantasy", "Horror"]).phrase()
        == "Fantasy or Horror")
    #expect(
      ListRule(field: .Tag, operator: .AllOf, values: ["Russia", "War"]).phrase()
        == "Russia and War")
    #expect(ListRule(field: .Genre, operator: .NoneOf, values: ["Comics"]).phrase() == "Not Comics")
    #expect(short.phrase() == "Under 200 pages")
    #expect(old.phrase() == "Before 1800")
    #expect(
      ListRule(field: .Published, operator: .Between, low: 1850, high: 1900).phrase() == "1850–1900"
    )
    #expect(
      ListRule(field: .Tag, operator: .AnyOf, values: ["a", "b", "c", "d", "e", "f"]).phrase()
        == "a, b, c or 3 more")
  }
  @Test("each rule counts the books it picks on its own, groups included") func counts() {
    let rules = ListRules(rules: [russia], groups: [ListRuleGroup(matchAll: false, rules: [short])])
    #expect(smartListRuleCounts(rules, pool, context) == [russia: 2, short: 2])
  }
  @Test("the rule that leaves nothing is named, with what would match without it") func culprit() {
    #expect(
      smartListEmptiedBy(ListRules(matchAll: true, rules: [russia, short, old]), pool, context)
        == ListsPair(old, 1))
  }
  @Test("no culprit while something matches, for any-of rules, or for a single rule") func none() {
    #expect(
      smartListEmptiedBy(ListRules(matchAll: true, rules: [russia, short]), pool, context) == nil)
    #expect(
      smartListEmptiedBy(
        ListRules(
          matchAll: false, rules: [old, ListRule(field: .Published, operator: .Under, high: 1700)]),
        pool, context) == nil)
    #expect(smartListEmptiedBy(ListRules(matchAll: true, rules: [old]), pool, context) == nil)
  }
  func book(_ id: String, _ pages: Int, _ year: Int, _ tags: [String]) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "lib", title: id, format: .EPUB,
      pageCount: pages, publishedYear: year, bookMetadata: BookMetadata(tags: tags))
  }
}
