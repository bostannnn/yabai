import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryMagicShelfRules.kt.

private let grimmoryFields: [(ListRuleField, String)] = [
  (.Author, "authors"), (.Genre, "categories"), (.Tag, "tags"), (.Mood, "moods"), (.Shelf, "shelf"),
  (.Series, "seriesName"),
  (.Language, "language"), (.Publisher, "publisher"), (.Format, "fileType"),
  (.Status, "readStatus"), (.Pages, "pageCount"),
  (.Published, "publishedDate"), (.LastRead, "lastReadTime"), (.Added, "addedOn"),
]
private let grimmoryStatuses: [(String, [String])] = [
  ("NOT_STARTED", ["UNREAD", "UNSET"]),
  ("IN_PROGRESS", ["READING", "RE_READING", "PARTIALLY_READ", "PAUSED"]), ("FINISHED", ["READ"]),
]
private let grimmoryArrays: [ListRuleField] = [.Author, .Genre, .Tag, .Mood, .Shelf]
private func ruleGroup(_ all: Bool, _ rules: [GrimmoryJSON]) -> GrimmoryJSON {
  .object([
    ("type", .string("group")), ("join", .string(all ? "and" : "or")), ("rules", .array(rules)),
  ])
}
private func ruleJSON(
  _ field: String, _ op: String, value: GrimmoryJSON? = nil, start: GrimmoryJSON? = nil,
  end: GrimmoryJSON? = nil
) -> GrimmoryJSON {
  .object(
    [
      ("field", GrimmoryJSON.string(field)), ("operator", .string(op)), ("value", value),
      ("valueStart", start), ("valueEnd", end),
    ].compactMap { k, v in v.map { (k, $0) } })
}
extension ListRules {
  public func toGrimmoryFilterJson(shelfIdByName: (String) -> String?) throws -> String {
    let nested = try groups.filter { !$0.rules.isEmpty }.map { group in
      ruleGroup(group.matchAll, try group.rules.map { try $0.grimmoryRule(shelfIdByName) })
    }
    return try ruleGroup(matchAll, rules.map { try $0.grimmoryRule(shelfIdByName) } + nested)
      .grimmoryWireJSON()
  }
}
extension ListRule {
  private func cantSay() -> GrimmoryArgumentError {
    GrimmoryArgumentError("A Grimmory magic shelf can't hold the rule “\(pill())”.")
  }
  fileprivate func grimmoryRule(_ shelfId: (String) -> String?) throws -> GrimmoryJSON {
    guard let name = grimmoryFields.first(where: { $0.0 == field })?.1,
      field.operators().contains(`operator`)
    else { throw cantSay() }
    guard isComplete else {
      throw GrimmoryArgumentError("The rule “\(field.label)” isn't finished.")
    }
    func number(_ n: Int?) -> GrimmoryJSON { n.map { .number(String($0)) } ?? .null }
    func date(_ year: Int?, _ suffix: String) throws -> GrimmoryJSON {
      guard let year else { throw cantSay() }
      return .string(
        String(format: "%04d", locale: Locale(identifier: "en_US_POSIX"), year) + suffix)
    }
    switch field {
    case .Pages:
      if `operator` == .Under { return ruleJSON(name, "less_than", value: number(high)) }
      if `operator` == .Over { return ruleJSON(name, "greater_than", value: number(low)) }
      return ruleJSON(name, "in_between", start: number(low), end: number(high))
    case .Published:
      if `operator` == .Under {
        return try ruleJSON(name, "less_than", value: date(high, "-01-01"))
      }
      if `operator` == .Over {
        return try ruleJSON(name, "greater_than", value: date(low, "-12-31"))
      }
      return try ruleJSON(name, "in_between", start: date(low, "-01-01"), end: date(high, "-12-31"))
    case .LastRead, .Added:
      guard let unit else { throw cantSay() }
      return ruleJSON(
        name, `operator` == .InLast ? "within_last" : "older_than", value: number(low),
        end: .string(unit == .Days ? "days" : unit == .Weeks ? "weeks" : "months"))
    default:
      let converted: [GrimmoryJSON]
      switch field {
      case .Format:
        converted = try values.map { v in
          guard
            let f = FormatType.allCases.first(where: { caseInsensitiveCompare($0.rawValue, v) == 0 }
            )
          else { throw cantSay() }
          return .string(rootLower(f.rawValue))
        }
      case .Status:
        converted = try distinctText(
          values.flatMap { v -> [String] in
            guard let names = grimmoryStatuses.first(where: { textEquals($0.0, v) })?.1 else {
              throw cantSay()
            }
            return names
          }
        ).map(GrimmoryJSON.string)
      case .Shelf:
        converted = try values.map { v in
          guard let id = shelfId(v) else {
            throw GrimmoryArgumentError("Grimmory has no shelf called “\(v)”.")
          }
          return grimmoryLongOrNull(id).map { .number(String($0)) } ?? .string(id)
        }
      default: converted = values.map(GrimmoryJSON.string)
      }
      return ruleJSON(
        name,
        `operator` == .AllOf
          ? "includes_all" : `operator` == .NoneOf ? "excludes_all" : "includes_any",
        value: .array(converted))
    }
  }
}
public func grimmoryFilterJsonToListRules(json: String, shelfNameById: (String) -> String?)
  -> ListRules?
{
  guard let root = try? GrimmoryJSON.parse(Data(json.utf8)), root.fields != nil,
    let all = root.joinMatchesAll(), let elements = root.ruleElements()
  else { return nil }
  var rules: [ListRule] = []
  var groups: [ListRuleGroup] = []
  for obj in elements {
    guard obj.fields != nil else { return nil }
    if obj["type"]?.text != "group" {
      guard let rule = obj.toListRule(shelfNameById) else { return nil }
      rules.append(rule)
    } else {
      guard let groupAll = obj.joinMatchesAll(), let members = obj.ruleElements() else {
        return nil
      }
      var groupRules: [ListRule] = []
      for member in members {
        guard member.fields != nil, member["type"]?.text != "group",
          let rule = member.toListRule(shelfNameById)
        else { return nil }
        groupRules.append(rule)
      }
      if !groupRules.isEmpty {
        groups.append(ListRuleGroup(matchAll: groupAll, rules: groupRules))
      } else if !all {
        return nil
      }
    }
  }
  return ListRules(matchAll: all, rules: rules, groups: groups)
}
extension GrimmoryJSON {
  fileprivate func joinMatchesAll() -> Bool? {
    guard let value = self["join"], value != .null else { return false }
    switch value.text {
    case "and": return true
    case "or": return false
    default: return nil
    }
  }
  fileprivate func ruleElements() -> [Self]? {
    guard let value = self["rules"], value != .null else { return [] }
    return value.elements?.filter { $0 != .null }
  }
  private func wholeNumber() -> Int? {
    guard self != .null, let text = content.map(trimmed) else { return nil }
    if let int = kotlinIntOrNull(text) { return int }
    guard let d = Double(text), d.isFinite, d.truncatingRemainder(dividingBy: 1) == 0,
      d >= Double(Int32.min), d <= Double(Int32.max)
    else { return nil }
    return Int(d)
  }
  fileprivate func toListRule(_ shelfName: (String) -> String?) -> ListRule? {
    guard let name = self["field"]?.text,
      let field = name == "genre"
        ? ListRuleField.Genre : grimmoryFields.first(where: { textEquals($0.1, name) })?.0,
      let op = self["operator"]?.text
    else { return nil }
    func number(_ key: String) -> Int? { self[key]?.wholeNumber() }
    func year(_ key: String, _ pattern: String) -> Int? {
      guard let text = self[key]?.text, let parts = regexGroups(pattern, text),
        let value = parts.dropFirst().first
      else { return nil }
      return kotlinIntOrNull(value)
    }
    switch field {
    case .Pages:
      switch op {
      case "less_than", "less_than_equal_to":
        guard let n = number("value") else { return nil }
        return ListRule(
          field: field, operator: .Under,
          high: op == "less_than" ? n : Int(Int32(truncatingIfNeeded: n) &+ 1))
      case "greater_than", "greater_than_equal_to":
        guard let n = number("value") else { return nil }
        return ListRule(
          field: field, operator: .Over,
          low: op == "greater_than" ? n : Int(Int32(truncatingIfNeeded: n) &- 1))
      case "equals":
        return number("value").map { ListRule(field: field, operator: .Between, low: $0, high: $0) }
      case "in_between":
        guard let low = number("valueStart"), let high = number("valueEnd") else { return nil }
        return ListRule(field: field, operator: .Between, low: low, high: high)
      default: return nil
      }
    case .Published:
      switch op {
      case "less_than":
        return year("value", #"^(\d{4})-01-01$"#).map {
          ListRule(field: field, operator: .Under, high: $0)
        }
      case "greater_than":
        return year("value", #"^(\d{4})-12-31$"#).map {
          ListRule(field: field, operator: .Over, low: $0)
        }
      case "in_between":
        let pattern = #"^(\d{4})-\d{2}-\d{2}(?:[T ].*)?$"#
        guard let low = year("valueStart", pattern), let high = year("valueEnd", pattern) else {
          return nil
        }
        return ListRule(field: field, operator: .Between, low: low, high: high)
      default: return nil
      }
    case .LastRead, .Added:
      guard op == "within_last" || op == "older_than", let amount = number("value"), amount > 0
      else { return nil }
      let unit = self["valueEnd"]?.content.map(rootLower)
      return ListRule(
        field: field, operator: op == "within_last" ? .InLast : .NotInLast,
        low: unit == "years" ? Int(Int32(truncatingIfNeeded: amount) &* 12) : amount,
        unit: unit == "weeks" ? .Weeks : unit == "months" || unit == "years" ? .Months : .Days)
    default:
      let isArray = grimmoryArrays.contains(field)
      let appOp: ListRuleOperator
      switch op {
      case "includes_any", "equals": appOp = .AnyOf
      case "includes_all": appOp = isArray ? .AllOf : .AnyOf
      case "excludes_all", "not_equals": appOp = .NoneOf
      default: return nil
      }
      var raw: [String] = []
      if let array = self["value"]?.elements {
        if (op == "equals" || op == "not_equals") && !isArray { return nil }
        for value in array {
          guard value != .null, let text = value.content else { return nil }
          raw.append(text)
        }
      } else if let value = self["value"], value != .null, let text = value.content {
        raw = [text]
      }
      if raw.isEmpty { return nil }
      var values: [String] = []
      for value in raw {
        let mapped: String?
        switch field {
        case .Format:
          mapped =
            FormatType.allCases.first { caseInsensitiveCompare($0.rawValue, value) == 0 }?.rawValue
        case .Status:
          mapped = grimmoryStatuses.first { $0.1.contains(where: { textEquals($0, value) }) }?.0
        case .Shelf: mapped = shelfName(value)
        default: mapped = value
        }
        guard let mapped else { return nil }
        values.append(mapped)
      }
      return ListRule(field: field, operator: appOp, values: distinctText(values))
    }
  }
}
