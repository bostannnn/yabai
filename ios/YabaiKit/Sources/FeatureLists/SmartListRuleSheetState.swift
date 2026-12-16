import CoreModel
import Foundation
import Observation

@MainActor @Observable public final class ListRuleValueState {
  public let field: ListRuleField
  public private(set) var rule: ListRule
  public private(set) var query = ""
  public private(set) var matching: Int?
  public private(set) var sections: [Section] = []
  public private(set) var valueCount = 0
  public private(set) var emptyLine = ""
  public private(set) var footnote = ""
  public let operators: [ListRuleOperator]
  @ObservationIgnored private var pool: [ReadableItem]
  @ObservationIgnored private var context: ListRuleContext
  private var samples = ModelStringMap<ReadableItem>()
  func sample(_ name: String) -> ReadableItem? { samples[rootLower(name)] }
  @ObservationIgnored private var counted: [ListsPair<String, Int>]
  @ObservationIgnored private let tagKindOf: (String) -> LibraryTagKind
  public struct Value: Identifiable {
    public var id: [UInt16] { textKey(value) }
    public let value: String, label: String
    public let count: Int
    public let checked: Bool
  }
  public struct Section: Identifiable {
    public let id: String
    public let title: String?
    public let values: [Value]
  }
  public struct Snapshot: Codable, Sendable {
    public var field: String
    public var query: String
  }
  public func save() -> Snapshot { Snapshot(field: field.rawValue, query: query) }
  public init(
    field: ListRuleField, initial: ListRule?, pool: [ReadableItem], context: ListRuleContext,
    shelfNames: [String], saved: Snapshot? = nil, tagKindOf: @escaping (String) -> LibraryTagKind = { _ in .THEME }
  ) {
    self.field = field
    query = saved?.field == field.rawValue ? saved?.query ?? "" : ""
    rule = initial ?? newRule(field)
    self.pool = pool
    self.context = context
    self.tagKindOf = tagKindOf
    operators = field.operators()
    var jackets = ModelStringMap<ReadableItem>()
    let counts = ruleValueCounts(field, pool, context) { key, item in
      if field == .Genre || field == .Series || field == .Tag { jackets[key] = item }
    }
    samples = jackets
    let known = ModelStringSet(counts.map { rootLower($0.first) })
    counted =
      counts
      + shelfNames.filter { field == .Shelf && !known.contains(rootLower($0)) }.map {
        ListsPair($0, 0)
      }
    derive()
  }
  public func update(pool: [ReadableItem], context: ListRuleContext, shelfNames: [String]) {
    self.pool = pool
    self.context = context
    var jackets = ModelStringMap<ReadableItem>()
    let counts = ruleValueCounts(field, pool, context) { key, item in
      if field == .Genre || field == .Series || field == .Tag { jackets[key] = item }
    }
    samples = jackets
    let known = ModelStringSet(counts.map { rootLower($0.first) })
    counted =
      counts
      + shelfNames.filter { field == .Shelf && !known.contains(rootLower($0)) }.map {
        ListsPair($0, 0)
      }
    derive()
  }
  public func change(_ update: (inout ListRule) -> Void) {
    let before = rule
    update(&rule)
    if rule != before { derive() }
  }
  public func setOperator(_ op: ListRuleOperator) { change { $0 = $0.withOperator(op) } }
  public func setQuery(_ query: String) {
    self.query = query
    deriveNames()
  }
  public func toggle(_ value: String) {
    let chosen = ModelStringSet(rule.values.map(rootLower))
    if chosen.contains(rootLower(value)) {
      rule.values.removeAll { caseInsensitiveCompare($0, value) == 0 }
    } else {
      rule.values.append(value)
    }
    derive()
  }
  public func number(_ text: String, high: Bool) {
    let digits = text.utf16.filter {
      UnicodeScalar($0).map { CharacterSet.decimalDigits.contains($0) } ?? false
    }.prefix(6)
    let value = kotlinIntOrNull(String(decoding: digits, as: UTF16.self))
    change { if high { $0.high = value } else { $0.low = value } }
  }
  private func derive() {
    matching = rule.isComplete ? pool.filter { rule.matches($0, context) }.count : nil
    footnote =
      matching.map { "\(field.label) \(rule.summary()) · \(rootLower(bookCountLabel($0))) now" }
      ?? field.missingHint()
    deriveNames()
  }
  private func deriveNames() {
    let known = ModelStringSet(counted.map { rootLower($0.first) })
    let values =
      rule.values.filter { !known.contains(rootLower($0)) }.map { ListsPair($0, 0) } + counted
    let chosen = ModelStringSet(rule.values.map(rootLower))
    let trimmedQuery = trimmed(query)
    valueCount = values.count
    let shown = values.filter {
      trimmedQuery.isEmpty || containsIgnoringCase(field.valueLabel($0.first), trimmedQuery)
    }
    func rows(_ values: [ListsPair<String, Int>]) -> [Value] {
      values.map {
        Value(
          value: $0.first, label: field.valueLabel($0.first), count: $0.second,
          checked: chosen.contains(rootLower($0.first)))
      }
    }
    if field == .Tag {
      sections = LibraryTagKind.allCases.compactMap { kind in
        let values = shown.filter { tagKindOf($0.first) == kind }
        return values.isEmpty
          ? nil : Section(id: kind.rawValue, title: kind.label(), values: rows(values))
      }
    } else {
      sections = [Section(id: "values", title: nil, values: rows(shown))]
    }
    emptyLine =
      shown.isEmpty
      ? (trimmedQuery.isEmpty
        ? "No book in your library has any \(field.plural()) yet."
        : "Nothing matches “\(trimmedQuery)”.") : ""
  }
}

public struct ListRulePickerSection: Identifiable {
  public let id: ListRuleSection
  public let fields: [ListRuleField]
  public static func sections(showShelf: Bool) -> [Self] {
    ListRuleSection.allCases.compactMap { section in
      let fields = ListRuleField.allCases.filter {
        $0.section == section && $0.isPickable && ($0 != .Shelf || showShelf)
      }
      return fields.isEmpty ? nil : Self(id: section, fields: fields)
    }
  }
}
