import Foundation
import Testing

@testable import CoreModel

struct ListRulesTest {

  private let day: Int64 = 24 * 60 * 60 * 1000
  private var now: Int64 { 1000 * day }
  private var sons: ReadableItem {
    book("sons", ["Russia", "19th century", "Family"], ["Classics"], 300, 1862, now - 3 * day)
  }
  private var ship: ReadableItem {
    book("ship", ["Space"], ["Science fiction"], 700, 1990, now - 90 * day)
  }
  private var yozh: ReadableItem { book("yozh", ["Ёжики"], ["Poetry"], nil, nil, nil) }
  private var context: ListRuleContext {
    let now = now
    let day = day
    return ListRuleContext(
      nowEpochMillis: now, readingStatus: { $0.id == "ship" ? .FINISHED : .NOT_STARTED },
      lastReadAtEpochMillis: { $0.id == "ship" ? now - 30 * day : nil },
      isDownloaded: { $0.id == "sons" })
  }
  private func rule(_ field: ListRuleField, _ op: ListRuleOperator, _ values: String...) -> ListRule
  { ListRule(field: field, operator: op, values: values) }
  private func book(
    _ id: String, _ tags: [String], _ genres: [String], _ pages: Int?, _ year: Int?, _ added: Int64?
  ) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: id == "ship" ? .GRIMMORY : .LOCAL, libraryId: "lib", title: id,
      format: .EPUB, pageCount: pages, addedAtEpochMillis: added, publishedYear: year,
      bookMetadata: BookMetadata(genres: genres, tags: tags))
  }

  @Test("names match any, all or none of the values, case and ё aside")
  func case1() throws {
    #expect(rule(.Tag, .AllOf, "russia", "19TH CENTURY").matches(sons, context))
    #expect(!rule(.Tag, .AllOf, "Russia", "Space").matches(sons, context))
    #expect(rule(.Genre, .AnyOf, "Poetry", "Classics").matches(sons, context))
    #expect(rule(.Tag, .AnyOf, "ежики").matches(yozh, context))
    #expect(rule(.Genre, .NoneOf, "Poetry").matches(ship, context))
    #expect(!rule(.Genre, .NoneOf, "Poetry").matches(yozh, context))
  }
  @Test("numbers, years and times leave out books that don't have them")
  func case2() throws {
    #expect(ListRule(field: .Pages, operator: .Under, high: 500).matches(sons, context))
    #expect(!ListRule(field: .Pages, operator: .Under, high: 500).matches(yozh, context))
    #expect(
      ListRule(field: .Published, operator: .Between, low: 1850, high: 1900).matches(sons, context))
    #expect(!ListRule(field: .Published, operator: .Over, low: 1990).matches(ship, context))
    let added = ListRule(field: .Added, operator: .InLast, low: 1, unit: .Weeks)
    #expect(added.matches(sons, context))
    #expect(!added.matches(ship, context))
    #expect(!added.matches(yozh, context))
    let read = ListRule(field: .LastRead, operator: .NotInLast, low: 3, unit: .Weeks)
    #expect(read.matches(ship, context))
    #expect(!read.matches(sons, context))
  }
  @Test("your reading and downloads come from the device")
  func case3() throws {
    #expect(rule(.Status, .AnyOf, LibraryReadingStatus.FINISHED.rawValue).matches(ship, context))
    #expect(ListRule(field: .Downloaded, operator: .Is).matches(sons, context))
    #expect(ListRule(field: .Downloaded, operator: .IsNot).matches(ship, context))
    #expect(rule(.Source, .AnyOf, SourceType.GRIMMORY.rawValue).matches(ship, context))
  }
  @Test("a list's rules join by all or any, and a group counts as one rule")
  func case4() throws {
    let rules = ListRules(
      matchAll: true, rules: [rule(.Tag, .AnyOf, "Russia")],
      groups: [
        ListRuleGroup(
          matchAll: false,
          rules: [
            rule(.Genre, .AnyOf, "Poetry"), ListRule(field: .Pages, operator: .Under, high: 400),
          ])
      ])
    #expect(rules.matches(sons, context))
    #expect(!rules.matches(ship, context))
    #expect(rules.copy { $0.matchAll = false }.matches(yozh, context))
  }
  @Test("rules come back from their text as they were saved")
  func case5() throws {
    let rules = ListRules(
      matchAll: false,
      rules: [
        rule(.Tag, .AllOf, "Russia", "a,b|c=d\ne"),
        ListRule(field: .Added, operator: .InLast, low: 30, unit: .Days),
      ],
      groups: [
        ListRuleGroup(
          matchAll: true,
          rules: [ListRule(field: .Published, operator: .Between, low: 1850, high: 1900)])
      ])
    #expect(try decodeListRules(rules.encode()) == rules)
    #expect(try decodeListRules("source=KAVITA\nformats=") == nil)
  }
  @Test("the library's filters become rules, its source first")
  func case6() throws {
    let rules = LibraryFilterState(
      formats: [.CBZ], fileLocations: [.LOCAL], readingStatuses: [.NOT_STARTED],
      pages: LibraryPageRange(max: 60), genres: ["Science fiction"]
    ).toListRules(.KAVITA)
    #expect(
      rules.rules == [
        rule(.Source, .AnyOf, "KAVITA"), rule(.Format, .AnyOf, "CBZ"),
        ListRule(field: .Downloaded, operator: .Is), rule(.Status, .AnyOf, "NOT_STARTED"),
        ListRule(field: .Pages, operator: .Under, high: 61),
        rule(.Genre, .AnyOf, "Science fiction"),
      ])
    #expect(!rules.fitsMagicShelf)
  }
  @Test("rules read as pills and summaries")
  func case7() throws {
    #expect(rule(.Tag, .AllOf, "Russia", "19th century").pill() == "Tag: Russia and 19th century")
    #expect(rule(.Genre, .AnyOf, "Classics", "Poetry").pill() == "Genre: Classics or Poetry")
    #expect(ListRule(field: .Pages, operator: .Under, high: 500).pill() == "Pages under 500")
    #expect(
      ListRule(field: .Published, operator: .Between, low: 1850, high: 1900).pill()
        == "Published 1850–1900")
    #expect(rule(.Status, .AnyOf, "IN_PROGRESS").pill() == "Status: Reading")
    #expect(
      rule(.Tag, .AllOf, "Russia", "19th century").summary() == "is all of: Russia, 19th century")
    #expect(
      ListRule(field: .LastRead, operator: .NotInLast, low: 3, unit: .Weeks).summary()
        == "not in the last 3 weeks")
  }
}
