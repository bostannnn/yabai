import Foundation
import Testing
@testable import CoreModel

struct ListRulesFixtureTest {
  @Test(.enabled(if: fixtureExists("ListRules")))
  func kotlinFixtures() throws {
    try runFixtures("ListRules", handlers: [
      "ListRule.isComplete": { i in
        try ((i.value("rule", ListRule.self)).isComplete).fixtureJSON
      },
      "ListRule.summary": { i in
        let rule = try i.value("rule", ListRule.self)
        let policy = try i.value("valueLabelPolicy", String.self)
        switch policy {
        case "field.valueLabel": return rule.summary().fixtureJSON
        case "mapOrIdentity":
          let labels = try i.value("valueLabels", ModelStringMap<String>.self)
          return rule.summary(valueLabel: { labels[$0] ?? $0 }).fixtureJSON
        default: throw FixtureFailure("Unknown valueLabelPolicy: \(policy)")
        }
      },
      "ListRule.pill": { i in
        let rule = try i.value("rule", ListRule.self)
        let policy = try i.value("valueLabelPolicy", String.self)
        switch policy {
        case "field.valueLabel": return rule.pill().fixtureJSON
        case "mapOrIdentity":
          let labels = try i.value("valueLabels", ModelStringMap<String>.self)
          return rule.pill(valueLabel: { labels[$0] ?? $0 }).fixtureJSON
        default: throw FixtureFailure("Unknown valueLabelPolicy: \(policy)")
        }
      },
      "ListRule.matches": { i in
        let status = try i.value("readingStatus", LibraryReadingStatus.self)
        let lastRead = try i.value("lastReadAtEpochMillis", Int64?.self)
        let downloaded = try i.value("isDownloaded", Bool.self)
        let context = try ListRuleContext(nowEpochMillis: i.value("nowEpochMillis"),
          readingStatus: { _ in status }, lastReadAtEpochMillis: { _ in lastRead }, isDownloaded: { _ in downloaded })
        return try (i.value("rule", ListRule.self)).matches(i.value("item"), context).fixtureJSON
      },
      "ListRules.matches": { i in
        let status = try i.value("readingStatus", LibraryReadingStatus.self)
        let lastRead = try i.value("lastReadAtEpochMillis", Int64?.self)
        let downloaded = try i.value("isDownloaded", Bool.self)
        let context = try ListRuleContext(nowEpochMillis: i.value("nowEpochMillis"),
          readingStatus: { _ in status }, lastReadAtEpochMillis: { _ in lastRead }, isDownloaded: { _ in downloaded })
        return try (i.value("rules", ListRules.self)).matches(i.value("item"), context).fixtureJSON
      },
      "ListRuleField.namesOf": { i in
        try ((i.value("field", ListRuleField.self)).namesOf(i.value("item"), facets: i.value("facets"))).fixtureJSON
      },
      "ListRuleField.operators": { i in
        try ((i.value("field", ListRuleField.self)).operators()).fixtureJSON
      },
      "ListRuleField.valueLabel": { i in
        try ((i.value("field", ListRuleField.self)).valueLabel(i.value("value"))).fixtureJSON
      },
      "ListRuleOperator.label": { i in
        try ((i.value("operator", ListRuleOperator.self)).label(i.value("field"))).fixtureJSON
      },
      "ListRules.isEmpty": { i in
        try ((i.value("rules", ListRules.self)).isEmpty).fixtureJSON
      },
      "ListRules.allRules": { i in
        try ((i.value("rules", ListRules.self)).allRules).fixtureJSON
      },
      "ListRules.fitsMagicShelf": { i in
        try ((i.value("rules", ListRules.self)).fitsMagicShelf).fixtureJSON
      },
      "ListRules.encode": { i in
        try ((i.value("rules", ListRules.self)).encode()).fixtureJSON
      },
      "decodeListRules": { i in
        try (decodeListRules(i.value("text"))).fixtureJSON
      },
      "LibraryFilterState.toListRules": { i in
        let places = try i.value("placeTags", ModelStringMap<[String]>.self)
        let times = try i.value("timeTags", ModelStringMap<[String]>.self)
        return try (i.value("filters", LibraryFilterState.self)).toListRules(i.value("sourceType"),
          placeTags: { places[$0] ?? [] }, timeTags: { times[$0] ?? [] }).fixtureJSON
      },
      "libraryPlaceTags": { i in
        try (libraryPlaceTags(i.value("place"), i.value("items"))).fixtureJSON
      },
      "libraryTimeTags": { i in
        try (libraryTimeTags(i.value("time"), i.value("items"))).fixtureJSON
      },
    ])
  }
}
