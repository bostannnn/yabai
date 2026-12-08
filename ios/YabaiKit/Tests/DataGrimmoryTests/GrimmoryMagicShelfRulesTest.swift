import CoreModel
import Foundation
import Testing

@testable import DataGrimmory

struct GrimmoryMagicShelfRulesTest {
  private func shelfIdByName(_ name: String) -> String? {
    ["Book club": "3", "Holiday": "8"][name]
  }
  private func shelfNameById(_ id: String) -> String? { ["3": "Book club", "8": "Holiday"][id] }
  private func read(_ json: String) -> ListRules? {
    grimmoryFilterJsonToListRules(json: json, shelfNameById: shelfNameById)
  }
  @Test("every field Grimmory can hold comes back as it went")
  func everyFieldGrimmoryCanHoldComesBackAsItWent() throws {
    let rules = ListRules(
      matchAll: true,
      rules: [
        ListRule(field: .Author, operator: .AllOf, values: ["Tolstoy", "Chekhov"]),
        ListRule(field: .Series, operator: .NoneOf, values: ["Discworld"]),
        ListRule(field: .Genre, operator: .AnyOf, values: ["Classics", "Poetry"]),
        ListRule(field: .Tag, operator: .AllOf, values: ["Russia", "19th century"]),
        ListRule(field: .Mood, operator: .NoneOf, values: ["Dark"]),
        ListRule(field: .Language, operator: .AnyOf, values: ["ru", "en"]),
        ListRule(field: .Publisher, operator: .AnyOf, values: ["Penguin"]),
        ListRule(field: .Pages, operator: .Between, low: 100, high: 400),
        ListRule(field: .Published, operator: .Between, low: 1850, high: 1900),
        ListRule(field: .Status, operator: .AnyOf, values: ["NOT_STARTED", "FINISHED"]),
        ListRule(field: .LastRead, operator: .NotInLast, low: 2, unit: .Months),
        ListRule(field: .Added, operator: .InLast, low: 30, unit: .Days),
        ListRule(field: .Format, operator: .AnyOf, values: ["EPUB", "PDF"]),
        ListRule(field: .Shelf, operator: .AllOf, values: ["Book club", "Holiday"]),
      ],
      groups: [
        ListRuleGroup(
          matchAll: false,
          rules: [
            ListRule(field: .Pages, operator: .Under, high: 500),
            ListRule(field: .Pages, operator: .Over, low: 50),
            ListRule(field: .Published, operator: .Under, high: 1900),
            ListRule(field: .Published, operator: .Over, low: 2020),
            ListRule(field: .Status, operator: .NoneOf, values: ["IN_PROGRESS"]),
            ListRule(field: .LastRead, operator: .InLast, low: 3, unit: .Weeks),
            ListRule(field: .Format, operator: .NoneOf, values: ["CBZ", "CBR"]),
            ListRule(field: .Shelf, operator: .NoneOf, values: ["Holiday"]),
          ],
        )
      ],
    )

    try assertEquals(rules, read(rules.toGrimmoryFilterJson(shelfIdByName: shelfIdByName)))
  }

  @Test("tags, genres and a page limit read as Grimmory's own rules")
  func tagsGenresAndAPageLimitReadAsGrimmorySOwnRules() throws {
    let rules = ListRules(
      matchAll: true,
      rules: [
        ListRule(field: .Tag, operator: .AllOf, values: ["Russia", "19th century"]),
        ListRule(field: .Genre, operator: .AnyOf, values: ["Classics", "Poetry"]),
        ListRule(field: .Pages, operator: .Under, high: 500),
      ],
    )

    try assertEquals(
      "{\"type\":\"group\",\"join\":\"and\",\"rules\":["
        + "{\"field\":\"tags\",\"operator\":\"includes_all\",\"value\":[\"Russia\",\"19th century\"]},"
        + "{\"field\":\"categories\",\"operator\":\"includes_any\",\"value\":[\"Classics\",\"Poetry\"]},"
        + "{\"field\":\"pageCount\",\"operator\":\"less_than\",\"value\":500}]}",
      rules.toGrimmoryFilterJson(shelfIdByName: shelfIdByName),
    )
  }

  @Test("years, statuses, times and shelves are written as Grimmory says them")
  func yearsStatusesTimesAndShelvesAreWrittenAsGrimmorySaysThem() throws {
    let rules = ListRules(
      matchAll: false,
      rules: [
        ListRule(field: .Published, operator: .Between, low: 1850, high: 1900),
        ListRule(field: .Status, operator: .NoneOf, values: ["NOT_STARTED", "IN_PROGRESS"]),
        ListRule(field: .Added, operator: .InLast, low: 2, unit: .Weeks),
        ListRule(field: .Shelf, operator: .AnyOf, values: ["Book club"]),
        ListRule(field: .Format, operator: .AnyOf, values: ["CBZ"]),
      ],
      groups: [ListRuleGroup(matchAll: true)],
    )

    try assertEquals(
      testJSON(
        "{\"type\":\"group\",\"join\":\"or\",\"rules\":[\n                  {\"field\":\"publishedDate\",\"operator\":\"in_between\",\"valueStart\":\"1850-01-01\",\"valueEnd\":\"1900-12-31\"},\n                  {\"field\":\"readStatus\",\"operator\":\"excludes_all\",\"value\":[\"UNREAD\",\"UNSET\",\"READING\",\"RE_READING\",\"PARTIALLY_READ\",\"PAUSED\"]},\n                  {\"field\":\"addedOn\",\"operator\":\"within_last\",\"value\":2,\"valueEnd\":\"weeks\"},\n                  {\"field\":\"shelf\",\"operator\":\"includes_any\",\"value\":[3]},\n                  {\"field\":\"fileType\",\"operator\":\"includes_any\",\"value\":[\"cbz\"]}]}",
      ),
      testJSON(rules.toGrimmoryFilterJson(shelfIdByName: shelfIdByName)),
    )
  }

  @Test("the web app's example reads as the app's rules")
  func theWebAppSExampleReadsAsTheAppSRules() throws {
    let json =
      "\n            {\"type\":\"group\",\"join\":\"and\",\"rules\":[\n             {\"field\":\"readStatus\",\"operator\":\"includes_any\",\"value\":[\"READING\",\"RE_READING\"]},\n             {\"field\":\"addedOn\",\"operator\":\"within_last\",\"value\":30,\"valueEnd\":\"days\"},\n             {\"type\":\"group\",\"join\":\"or\",\"rules\":[\n               {\"field\":\"tags\",\"operator\":\"includes_all\",\"value\":[\"Space Opera\",\"Military\"]},\n               {\"field\":\"pageCount\",\"operator\":\"in_between\",\"value\":\"\",\"valueStart\":200,\"valueEnd\":400},\n               {\"field\":\"publishedDate\",\"operator\":\"greater_than\",\"value\":\"2020-12-31\"}]}]}\n        "

    try assertEquals(
      ListRules(
        matchAll: true,
        rules: [
          ListRule(field: .Status, operator: .AnyOf, values: ["IN_PROGRESS"]),
          ListRule(field: .Added, operator: .InLast, low: 30, unit: .Days),
        ],
        groups: [
          ListRuleGroup(
            matchAll: false,
            rules: [
              ListRule(field: .Tag, operator: .AllOf, values: ["Space Opera", "Military"]),
              ListRule(field: .Pages, operator: .Between, low: 200, high: 400),
              ListRule(field: .Published, operator: .Over, low: 2020),
            ],
          )
        ],
      ),
      read(json),
    )
  }

  @Test("other ways of saying the same rules are read too")
  func otherWaysOfSayingTheSameRulesAreReadToo() throws {
    let json =
      "\n            {\"name\":\"Mine\",\"rules\":[\n             {\"field\":\"genre\",\"operator\":\"equals\",\"value\":\"Poetry\"},\n             {\"field\":\"seriesName\",\"operator\":\"includes_all\",\"value\":[\"Discworld\"]},\n             {\"field\":\"language\",\"operator\":\"not_equals\",\"value\":\"en\"},\n             {\"field\":\"readStatus\",\"operator\":\"equals\",\"value\":\"UNSET\"},\n             {\"field\":\"pageCount\",\"operator\":\"less_than_equal_to\",\"value\":\"300\"},\n             {\"field\":\"pageCount\",\"operator\":\"greater_than_equal_to\",\"value\":100.0},\n             {\"field\":\"publishedDate\",\"operator\":\"in_between\",\"valueStart\":\"1851-03-04\",\"valueEnd\":\"1899-06-30\"},\n             {\"field\":\"lastReadTime\",\"operator\":\"older_than\",\"value\":\"1\",\"valueEnd\":\"years\"},\n             {\"field\":\"addedOn\",\"operator\":\"within_last\",\"value\":5},\n             {\"field\":\"shelf\",\"operator\":\"includes_any\",\"value\":[\"8\"]},\n             {\"field\":\"fileType\",\"operator\":\"includes_all\",\"value\":[\"epub\"]}]}\n        "

    try assertEquals(
      ListRules(
        matchAll: false,
        rules: [
          ListRule(field: .Genre, operator: .AnyOf, values: ["Poetry"]),
          ListRule(field: .Series, operator: .AnyOf, values: ["Discworld"]),
          ListRule(field: .Language, operator: .NoneOf, values: ["en"]),
          ListRule(field: .Status, operator: .AnyOf, values: ["NOT_STARTED"]),
          ListRule(field: .Pages, operator: .Under, high: 301),
          ListRule(field: .Pages, operator: .Over, low: 99),
          ListRule(field: .Published, operator: .Between, low: 1851, high: 1899),
          ListRule(field: .LastRead, operator: .NotInLast, low: 12, unit: .Months),
          ListRule(field: .Added, operator: .InLast, low: 5, unit: .Days),
          ListRule(field: .Shelf, operator: .AnyOf, values: ["Holiday"]),
          ListRule(field: .Format, operator: .AnyOf, values: ["EPUB"]),
        ],
      ),
      read(json),
    )
  }

  @Test("rules the app can't say read as null")
  func rulesTheAppCanTSayReadAsNull() throws {
    func shelf(_ rules: String...) -> String {
      #"{"type":"group","join":"and","rules":["# + rules.joined(separator: ",") + "]}"
    }

    let unreadable = [
      "an unknown field": shelf(
        "{\"field\":\"narrator\",\"operator\":\"includes_any\",\"value\":[\"Fry\"]}"),
      "a library": shelf("{\"field\":\"library\",\"operator\":\"includes_any\",\"value\":[1]}"),
      "an unknown operator": shelf(
        "{\"field\":\"tags\",\"operator\":\"contains\",\"value\":\"war\"}"),
      "a group in a group": shelf(
        "{\"type\":\"group\",\"join\":\"or\",\"rules\":[{\"type\":\"group\",\"join\":\"and\",\"rules\":["
          + "{\"field\":\"tags\",\"operator\":\"includes_any\",\"value\":[\"Russia\"]}]}]}",
      ),
      "won't read": shelf(
        "{\"field\":\"readStatus\",\"operator\":\"includes_any\",\"value\":[\"READING\",\"WONT_READ\"]}"
      ),
      "an unknown file type": shelf(
        "{\"field\":\"fileType\",\"operator\":\"includes_any\",\"value\":[\"mobi\"]}"),
      "an unknown shelf": shelf(
        "{\"field\":\"shelf\",\"operator\":\"includes_any\",\"value\":[99]}"),
      "a date that isn't a year's edge": shelf(
        "{\"field\":\"publishedDate\",\"operator\":\"less_than\",\"value\":\"2020-06-15\"}"),
      "this period": shelf(
        "{\"field\":\"addedOn\",\"operator\":\"this_period\",\"value\":\"month\"}"),
      "equals a list on a one-value field": shelf(
        "{\"field\":\"seriesName\",\"operator\":\"equals\",\"value\":[\"Discworld\"]}"),
      "an empty group under any":
        "{\"type\":\"group\",\"join\":\"or\",\"rules\":[{\"field\":\"tags\",\"operator\":\"includes_any\",\"value\":[\"Russia\"]},"
        + "{\"type\":\"group\",\"join\":\"and\",\"rules\":[]}]}",
      "not JSON": "Russia",
    ]

    for (label, json) in unreadable { #expect(read(json) == nil, "\(label)") }
  }

  @Test("an empty group under all changes nothing and is dropped")
  func anEmptyGroupUnderAllChangesNothingAndIsDropped() throws {
    let rules = read(
      "{\"type\":\"group\",\"join\":\"and\",\"rules\":[{\"field\":\"tags\",\"operator\":\"includes_any\",\"value\":[\"Russia\"]},"
        + "{\"type\":\"group\",\"join\":\"or\",\"rules\":[]}]}",
    )

    assertEquals(
      ListRules(
        matchAll: true, rules: [ListRule(field: .Tag, operator: .AnyOf, values: ["Russia"])]), rules
    )
  }

  @Test("rules only this device knows can't be written")
  func rulesOnlyThisDeviceKnowsCanTBeWritten() throws {
    let cases: [(ListRule, String)] = [
      (ListRule(field: .Downloaded, operator: .Is), "Downloaded"),
      (ListRule(field: .Source, operator: .AnyOf, values: ["KAVITA"]), "Source: Kavita"),
      (ListRule(field: .Library, operator: .AnyOf, values: ["1"]), "Library: 1"),
    ]
    for (rule, named) in cases {
      do {
        _ = try ListRules(groups: [ListRuleGroup(rules: [rule])]).toGrimmoryFilterJson(
          shelfIdByName: shelfIdByName)
        Issue.record("Expected refusal")
      } catch let error as GrimmoryArgumentError { #expect(error.message.contains(named)) }
    }
  }
  @Test("a shelf Grimmory has no id for can't be written")
  func aShelfGrimmoryHasNoIdForCanTBeWritten() throws {
    do {
      _ = try ListRules(rules: [ListRule(field: .Shelf, operator: .AnyOf, values: ["Gone"])])
        .toGrimmoryFilterJson(shelfIdByName: shelfIdByName)
      Issue.record("Expected refusal")
    } catch let error as GrimmoryArgumentError { #expect(error.message.contains("Gone")) }
  }
}
