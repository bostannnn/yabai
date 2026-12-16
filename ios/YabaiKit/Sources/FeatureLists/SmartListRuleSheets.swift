import CoreModel

public let SearchFromCount = 12
public func newRule(_ field: ListRuleField) -> ListRule {
  ListRule(
    field: field, operator: field.operators().first ?? .AnyOf,
    low: field.values == .Time ? 30 : nil, unit: field.values == .Time ? .Days : nil)
}
extension ListRule {
  public func withOperator(_ op: ListRuleOperator) -> ListRule {
    copy { r in
      r.operator = op
      if op == .Under {
        r.high = high ?? low
        r.low = nil
      }
      if op == .Over {
        r.low = low ?? high
        r.high = nil
      }
    }
  }
  public func cleaned() -> ListRule {
    copy { r in
      switch `operator` {
      case .Under:
        r.low = nil
        r.values = []
      case .Over:
        r.high = nil
        r.values = []
      case .Between: r.values = []
      case .InLast, .NotInLast:
        r.high = nil
        r.values = []
      case .Is, .IsNot:
        r.values = []
        r.low = nil
        r.high = nil
      default:
        r.low = nil
        r.high = nil
        r.unit = nil
      }
    }
  }
}
extension ListRuleField {
  public func missingHint() -> String {
    switch values {
    case .Names, .ReadingStatus: "Pick at least one."
    case .Number, .Year: "Type a number."
    case .Time: "Type how long."
    case .YesNo: ""
    }
  }
  public func plural() -> String {
    switch self {
    case .Series: "series"
    case .Shelf: "shelves"
    case .Library: "libraries"
    case .Status: "statuses"
    default: rootLower(label) + "s"
    }
  }
}
extension LibraryTagKind {
  public func label() -> String {
    switch self {
    case .PLACE: "Set in"
    case .ERA: "When"
    case .THEME: "About"
    }
  }
}
public func ruleValueCounts(
  _ field: ListRuleField, _ pool: [ReadableItem], _ context: ListRuleContext,
  sample: (String, ReadableItem) -> Void = { _, _ in }
) -> [ListsPair<String, Int>] {
  if field == .Status {
    return LibraryReadingStatus.allCases.map { status in
      ListsPair(status.rawValue, pool.filter { context.readingStatus($0) == status }.count)
    }
  }
  var counts = ModelStringMap<Int>()
  var spelling = ModelStringMap<String>()
  for item in pool {
    for value in field.namesOf(item) {
      let key = rootLower(trimmed(value))
      if key.isEmpty { continue }
      if spelling[key] == nil {
        spelling[key] = trimmed(value)
        sample(key, item)
      }
      counts[key, default: 0] += 1
    }
  }
  return counts.map { ListsPair(spelling[$0.key] ?? $0.key, $0.value) }.sorted {
    $0.second != $1.second ? $0.second > $1.second : caseInsensitiveCompare($0.first, $1.first) < 0
  }
}
