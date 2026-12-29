// Port of ListRules.kt. Keep behavior aligned with Android.
import Foundation

public enum ListRuleSection: String, CaseIterable, Sendable, Hashable {
  case AboutTheBook, YourReading, InYourLibrary
  public var label: String {
    switch self {
    case .AboutTheBook: "About the book"
    case .YourReading: "Your reading"
    case .InYourLibrary: "In your library"
    }
  }
}

public enum ListRuleValues: String, CaseIterable, Sendable, Hashable {
  case Names, Number, Year, ReadingStatus, Time, YesNo
}

public enum ListRuleOperator: String, CaseIterable, Sendable, Hashable {
  case AnyOf, AllOf, NoneOf, Under, Over, Between, InLast, NotInLast, Is, IsNot
}

public struct ListRule: Hashable, Sendable, ModelCopying {
  public var field: ListRuleField
  public var `operator`: ListRuleOperator
  public var values: [String]
  public var low: Int?
  public var high: Int?
  public var unit: ListRuleTimeUnit?

  public init(
    field: ListRuleField,
    `operator`: ListRuleOperator,
    values: [String] = [],
    low: Int? = nil,
    high: Int? = nil,
    unit: ListRuleTimeUnit? = nil
  ) {
    self.field = field
    self.operator = `operator`
    self.values = values
    self.low = low
    self.high = high
    self.unit = unit
  }
}

public struct ListRuleGroup: Hashable, Sendable, ModelCopying {
  public var matchAll: Bool
  public var rules: [ListRule]

  public init(
    matchAll: Bool = false,
    rules: [ListRule] = []
  ) {
    self.matchAll = matchAll
    self.rules = rules
  }
}

public struct ListRules: Hashable, Sendable, ModelCopying {
  public var matchAll: Bool
  public var rules: [ListRule]
  public var groups: [ListRuleGroup]

  public init(
    matchAll: Bool = true,
    rules: [ListRule] = [],
    groups: [ListRuleGroup] = []
  ) {
    self.matchAll = matchAll
    self.rules = rules
    self.groups = groups
  }
}

public enum ListRuleField: String, CaseIterable, Sendable, Hashable {
  case Author, Series, Genre, Tag, Mood, Language, Publisher, Pages, Published, Status, LastRead,
    Added, Format, Shelf, Downloaded, Source, Library
  public var label: String {
    switch self {
    case .Author: "Author"
    case .Series: "Series"
    case .Genre: "Genre"
    case .Tag: "Tag"
    case .Mood: "Mood"
    case .Language: "Language"
    case .Publisher: "Publisher"
    case .Pages: "Pages"
    case .Published: "Published"
    case .Status: "Status"
    case .LastRead: "Last read"
    case .Added: "Added"
    case .Format: "Format"
    case .Shelf: "Grimmory shelf"
    case .Downloaded: "Downloaded"
    case .Source: "Source"
    case .Library: "Library"
    }
  }
  public var values: ListRuleValues {
    switch self {
    case .Author: .Names
    case .Series: .Names
    case .Genre: .Names
    case .Tag: .Names
    case .Mood: .Names
    case .Language: .Names
    case .Publisher: .Names
    case .Pages: .Number
    case .Published: .Year
    case .Status: .ReadingStatus
    case .LastRead: .Time
    case .Added: .Time
    case .Format: .Names
    case .Shelf: .Names
    case .Downloaded: .YesNo
    case .Source: .Names
    case .Library: .Names
    }
  }
  public var section: ListRuleSection {
    switch self {
    case .Author: .AboutTheBook
    case .Series: .AboutTheBook
    case .Genre: .AboutTheBook
    case .Tag: .AboutTheBook
    case .Mood: .AboutTheBook
    case .Language: .AboutTheBook
    case .Publisher: .AboutTheBook
    case .Pages: .AboutTheBook
    case .Published: .AboutTheBook
    case .Status: .YourReading
    case .LastRead: .YourReading
    case .Added: .InYourLibrary
    case .Format: .InYourLibrary
    case .Shelf: .InYourLibrary
    case .Downloaded: .InYourLibrary
    case .Source: .InYourLibrary
    case .Library: .InYourLibrary
    }
  }
  public var hint: String {
    switch self {
    case .Author: "Any of, all of, none of"
    case .Series: "Any of, none of"
    case .Genre: "Any of, all of, none of"
    case .Tag: "Set in, when, about"
    case .Mood: "Any of, all of, none of"
    case .Language: "Any of, none of"
    case .Publisher: "Any of, none of"
    case .Pages: "Under, over, between"
    case .Published: "Before, after, between"
    case .Status: "Not started, reading, finished"
    case .LastRead: "In the last, not in the last"
    case .Added: "In the last, not in the last"
    case .Format: "EPUB, PDF, CBZ, CBR"
    case .Shelf: "Any of, all of, none of"
    case .Downloaded: "On this device or not"
    case .Source: "Kavita, Grimmory, Local"
    case .Library: "Any of, none of"
    }
  }
  public var canMatchAll: Bool {
    [Self.Author, Self.Genre, Self.Tag, Self.Mood, Self.Shelf].contains(self)
  }
  public var onDeviceOnly: Bool { [Self.Downloaded, Self.Source].contains(self) }
  public var isPickable: Bool { ![Self.Library].contains(self) }
}

public enum ListRuleTimeUnit: String, CaseIterable, Sendable, Hashable {
  case Days, Weeks, Months
  public var singular: String {
    switch self {
    case .Days: "day"
    case .Weeks: "week"
    case .Months: "month"
    }
  }
  public var plural: String { singular + "s" }
  public var millis: Int64 { (self == .Days ? 1 : self == .Weeks ? 7 : 30) * 24 * 60 * 60 * 1000 }
}
public struct ListRuleContext: Sendable {
  public let nowEpochMillis: Int64
  public let readingStatus: @Sendable (ReadableItem) -> LibraryReadingStatus
  public let lastReadAtEpochMillis: @Sendable (ReadableItem) -> Int64?
  public let isDownloaded: @Sendable (ReadableItem) -> Bool
  public init(
    nowEpochMillis: Int64,
    readingStatus: @escaping @Sendable (ReadableItem) -> LibraryReadingStatus,
    lastReadAtEpochMillis: @escaping @Sendable (ReadableItem) -> Int64?,
    isDownloaded: @escaping @Sendable (ReadableItem) -> Bool
  ) {
    self.nowEpochMillis = nowEpochMillis
    self.readingStatus = readingStatus
    self.lastReadAtEpochMillis = lastReadAtEpochMillis
    self.isDownloaded = isDownloaded
  }
}
extension ListRules {
  public var isEmpty: Bool { rules.isEmpty && groups.allSatisfy { $0.rules.isEmpty } }
  public var allRules: [ListRule] { rules + groups.flatMap(\.rules) }
  public var fitsMagicShelf: Bool {
    !allRules.contains { $0.field.onDeviceOnly || $0.field == .Library }
  }
  public func matches(_ item: ReadableItem, _ context: ListRuleContext) -> Bool {
    let f = item.facetMetadata()
    let results =
      rules.map { $0.matches(item, f, context) }
      + groups.filter { !$0.rules.isEmpty }.map { $0.matches(item, f, context) }
    return results.isEmpty || (matchAll ? results.allSatisfy { $0 } : results.contains(true))
  }
  public func encode() -> String {
    var lines = ["rules=2", "match=\(matchAll ? "all" : "any")"]
    lines += rules.map { "rule=" + $0.encodeLine() }
    for group in groups {
      lines.append("group=\(group.matchAll ? "all" : "any")")
      lines += group.rules.map { "rule=" + $0.encodeLine() }
      lines.append("end")
    }
    return lines.joined(separator: "\n")
  }
}
extension ListRuleGroup {
  fileprivate func matches(
    _ item: ReadableItem, _ facets: ReadableItemFacetMetadata, _ context: ListRuleContext
  ) -> Bool {
    let results = rules.map { $0.matches(item, facets, context) }
    return matchAll ? results.allSatisfy { $0 } : results.contains(true)
  }
}
extension ListRule {
  public var isComplete: Bool {
    switch `operator` {
    case .AnyOf, .AllOf, .NoneOf: !values.isEmpty
    case .Under: high != nil
    case .Over: low != nil
    case .Between: low.flatMap { lo in high.map { lo <= $0 } } ?? false
    case .InLast, .NotInLast: (low.map { $0 > 0 } ?? false) && unit != nil
    case .Is, .IsNot: true
    }
  }
  public func matches(_ item: ReadableItem, _ context: ListRuleContext) -> Bool {
    matches(item, item.facetMetadata(), context)
  }
  fileprivate func matches(
    _ item: ReadableItem, _ facets: ReadableItemFacetMetadata, _ context: ListRuleContext
  ) -> Bool {
    switch field.values {
    case .Names: return matchesNames(field.namesOf(item, facets: facets))
    case .ReadingStatus: return matchesNames([context.readingStatus(item).rawValue])
    case .Number:
      return matchesNumber(field == .Pages ? item.pageCount.flatMap { $0 > 0 ? $0 : nil } : nil)
    case .Year: return matchesNumber(item.publishedYear)
    case .Time:
      let at = (field == .LastRead ? context.lastReadAtEpochMillis(item) : item.addedAtEpochMillis)
        .flatMap { $0 > 0 ? $0 : nil }
      guard let at, let low, let unit else { return false }
      let threshold = context.nowEpochMillis &- (Int64(low) &* unit.millis)
      switch `operator` {
      case .InLast: return at >= threshold
      case .NotInLast: return at < threshold
      default: return false
      }
    case .YesNo:
      return `operator` == .IsNot ? !context.isDownloaded(item) : context.isDownloaded(item)
    }
  }
  /// A value as rules compare it: case, width and ё aside, as the library's own filters do. Accents count here.
  private func ruleKey(_ text: String) -> String {
    let value = trimmed(text)
    if value.utf8.allSatisfy({ $0 < 128 }) { return value.lowercased() }
    return rootLower(value.precomposedStringWithCompatibilityMapping.precomposedStringWithCanonicalMapping)
      .replacingOccurrences(of: "ё", with: "е", options: .literal)
  }
  private func matchesNames(_ itemValues: [String]) -> Bool {
    let have = Set(itemValues.map { textKey(ruleKey($0)) })
    let wanted = values.map { textKey(ruleKey($0)) }
    switch `operator` {
    case .AnyOf: return wanted.contains { have.contains($0) }
    case .AllOf: return !wanted.isEmpty && wanted.allSatisfy { have.contains($0) }
    case .NoneOf: return !wanted.contains { have.contains($0) }
    default: return false
    }
  }
  private func matchesNumber(_ value: Int?) -> Bool {
    guard let value else { return false }
    switch `operator` {
    case .Under: return high.map { value < $0 } ?? false
    case .Over: return low.map { value > $0 } ?? false
    case .Between: return (low.map { value >= $0 } ?? false) && (high.map { value <= $0 } ?? false)
    default: return false
    }
  }
  public func summary(valueLabel: ((String) -> String)? = nil) -> String {
    let names = values.map(valueLabel ?? field.valueLabel).joined(separator: ", ")
    let low = low.map(String.init) ?? ""
    let high = high.map(String.init) ?? ""
    switch `operator` {
    case .AnyOf: return "is any of: \(names)"
    case .AllOf: return "is all of: \(names)"
    case .NoneOf: return "is none of: \(names)"
    case .Under: return "\(field.values == .Year ? "before" : "under") \(high)"
    case .Over: return "\(field.values == .Year ? "after" : "over") \(low)"
    case .Between: return "between \(low) and \(high)"
    case .InLast: return "in the last \(timeSpan())"
    case .NotInLast: return "not in the last \(timeSpan())"
    case .Is: return "yes"
    case .IsNot: return "no"
    }
  }
  public func pill(valueLabel: ((String) -> String)? = nil) -> String {
    let shown = values.map(valueLabel ?? field.valueLabel)
    func joined(_ word: String) -> String {
      guard shown.count > 1, let last = shown.last else { return shown.first ?? "" }
      return shown.dropLast().joined(separator: ", ") + " \(word) " + last
    }
    let low = low.map(String.init) ?? ""
    let high = high.map(String.init) ?? ""
    switch `operator` {
    case .AnyOf: return "\(field.label): \(joined("or"))"
    case .AllOf: return "\(field.label): \(joined("and"))"
    case .NoneOf: return "\(field.label): not \(joined("or"))"
    case .Under: return "\(field.label) \(field.values == .Year ? "before" : "under") \(high)"
    case .Over: return "\(field.label) \(field.values == .Year ? "after" : "over") \(low)"
    case .Between: return "\(field.label) \(low)–\(high)"
    case .InLast: return "\(field.label) in the last \(timeSpan())"
    case .NotInLast: return "\(field.label) over \(timeSpan()) ago"
    case .Is: return field.label
    case .IsNot: return "Not \(rootLower(field.label))"
    }
  }
  private func timeSpan() -> String {
    guard let low else { return "" }
    let u = unit ?? .Days
    return "\(low) \(low == 1 ? u.singular : u.plural)"
  }
  fileprivate func encodeLine() -> String {
    [
      field.rawValue, `operator`.rawValue, values.map(formEncode).joined(separator: ","),
      low.map(String.init) ?? "", high.map(String.init) ?? "", unit?.rawValue ?? "",
    ].joined(separator: "|")
  }
}
extension ListRuleField {
  public func namesOf(_ item: ReadableItem, facets: ReadableItemFacetMetadata? = nil) -> [String] {
    let f = facets ?? item.facetMetadata()
    switch self {
    case .Author: return distinctText(f.authors + f.writers)
    case .Series: return f.series
    case .Genre: return f.genres
    case .Tag: return f.tags
    case .Mood: return f.moods
    case .Language: return f.languages
    case .Publisher: return f.publishers
    case .Shelf: return f.shelves
    case .Format: return [item.format.rawValue]
    case .Source: return [item.sourceType.rawValue]
    case .Library: return [item.libraryId]
    default: return []
    }
  }
  public func operators() -> [ListRuleOperator] {
    switch values {
    case .Names: canMatchAll ? [.AnyOf, .AllOf, .NoneOf] : [.AnyOf, .NoneOf]
    case .ReadingStatus: [.AnyOf, .NoneOf]
    case .Number, .Year: [.Under, .Over, .Between]
    case .Time: [.InLast, .NotInLast]
    case .YesNo: [.Is, .IsNot]
    }
  }
  public func valueLabel(_ value: String) -> String {
    if self == .Status {
      switch value {
      case "NOT_STARTED": return "Not started"
      case "IN_PROGRESS": return "Reading"
      case "FINISHED": return "Finished"
      default: return value
      }
    }
    if self == .Source {
      return SourceType.allCases.first(where: { textEquals($0.rawValue, value) })?.displayName()
        ?? value
    }
    return value
  }
}
extension ListRuleOperator {
  public func label(_ field: ListRuleField) -> String {
    switch self {
    case .AnyOf: "Any of"
    case .AllOf: "All of"
    case .NoneOf: "None of"
    case .Under: field.values == .Year ? "Before" : "Under"
    case .Over: field.values == .Year ? "After" : "Over"
    case .Between: "Between"
    case .InLast: "In the last"
    case .NotInLast: "Not in the last"
    case .Is: "Yes"
    case .IsNot: "No"
    }
  }
}
public enum ListRulesDecodingError: Error, Equatable { case malformedPercentEscape }
public func formEncode(_ text: String) -> String {
  text.utf8.map { byte in
    if (65...90).contains(byte) || (97...122).contains(byte) || (48...57).contains(byte)
      || [45, 95, 46, 42].contains(byte)
    {
      return String(UnicodeScalar(byte))
    }
    return byte == 32 ? "+" : String(format: "%%%02X", byte)
  }.joined()
}
public func formDecode(_ text: String) throws -> String {
  let bytes = Array(text.utf8)
  var out: [UInt8] = []
  var i = 0
  while i < bytes.count {
    if bytes[i] == 37 {
      guard i + 2 < bytes.count,
        let byte = UInt8(String(decoding: bytes[(i + 1)...(i + 2)], as: UTF8.self), radix: 16)
      else { throw ListRulesDecodingError.malformedPercentEscape }
      out.append(byte)
      i += 3
    } else {
      out.append(bytes[i] == 43 ? 32 : bytes[i])
      i += 1
    }
  }
  return String(decoding: out, as: UTF8.self)
}
public func decodeListRules(_ text: String?) throws -> ListRules? {
  guard let text else { return nil }
  let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(
    of: "\r", with: "\n"
  ).components(separatedBy: "\n").filter { !trimmed($0).isEmpty }
  guard let first = lines.first, literalPrefix(first, "rules=") else { return nil }
  var result = ListRules()
  var group: ListRuleGroup?
  for line in lines.dropFirst() {
    if literalPrefix(line, "match=") {
      result.matchAll = !textEquals(
        String(decoding: line.utf16.dropFirst(6), as: UTF16.self), "any")
    } else if literalPrefix(line, "group=") {
      group = ListRuleGroup(
        matchAll: textEquals(String(decoding: line.utf16.dropFirst(6), as: UTF16.self), "all"))
    } else if textEquals(line, "end") {
      if let g = group { result.groups.append(g) }
      group = nil
    } else if literalPrefix(line, "rule="),
      let rule = try decodeRuleLine(String(decoding: line.utf16.dropFirst(5), as: UTF16.self))
    {
      if group != nil { group?.rules.append(rule) } else { result.rules.append(rule) }
    }
  }
  if let group { result.groups.append(group) }
  return result
}
private func decodeRuleLine(_ line: String) throws -> ListRule? {
  let p = line.components(separatedBy: "|")
  guard p.count >= 6,
    let field = ListRuleField.allCases.first(where: { textEquals($0.rawValue, p[0]) }),
    let op = ListRuleOperator.allCases.first(where: { textEquals($0.rawValue, p[1]) })
  else { return nil }
  return ListRule(
    field: field, operator: op,
    values: try p[2].components(separatedBy: ",").filter { !$0.isEmpty }.map(formDecode),
    low: kotlinIntOrNull(p[3]), high: kotlinIntOrNull(p[4]),
    unit: ListRuleTimeUnit.allCases.first(where: { textEquals($0.rawValue, p[5]) }))
}
extension LibraryFilterState {
  public func toListRules(
    _ sourceType: SourceType, placeTags: (String) -> [String] = { [$0] },
    timeTags: (String) -> [String] = { [$0] }
  ) -> ListRules {
    var rules = [ListRule(field: .Source, operator: .AnyOf, values: [sourceType.rawValue])]
    func add(_ field: ListRuleField, _ values: [String]) {
      if !values.isEmpty {
        rules.append(ListRule(field: field, operator: .AnyOf, values: values.sorted(by: textLess)))
      }
    }
    add(.Format, formats.map(\.rawValue))
    add(.Library, Array(libraries))
    if fileLocations.count == 1 {
      rules.append(
        ListRule(field: .Downloaded, operator: fileLocations.contains(.LOCAL) ? .Is : .IsNot))
    }
    add(.Status, readingStatuses.map(\.rawValue))
    if let pages {
      if let min = pages.min, let max = pages.max {
        rules.append(ListRule(field: .Pages, operator: .Between, low: min, high: max))
      } else if let min = pages.min {
        rules.append(
          ListRule(field: .Pages, operator: .Over, low: Int(Int32(truncatingIfNeeded: min) &- 1)))
      } else if let max = pages.max {
        rules.append(
          ListRule(field: .Pages, operator: .Under, high: Int(Int32(truncatingIfNeeded: max) &+ 1)))
      }
    }
    add(.Author, Array(authors))
    add(.Series, Array(series))
    add(.Publisher, Array(publishers))
    add(.Genre, Array(genres))
    add(.Tag, Array(tags))
    add(.Language, Array(languages))
    add(.Tag, distinctText(places.flatMap(placeTags)))
    add(.Tag, distinctText(times.flatMap(timeTags)))
    add(.Mood, Array(moods))
    return ListRules(matchAll: true, rules: rules)
  }
}
public func libraryPlaceTags(_ place: String, _ items: [ReadableItem]) -> [String] {
  [place]
    + distinctText(
      items.flatMap { $0.facetMetadata().tags }.filter {
        libraryPlaceCountry($0).map { textEquals($0, place) } ?? false
      })
}
public func libraryTimeTags(_ time: String, _ items: [ReadableItem]) -> [String] {
  [time]
    + distinctText(
      items.flatMap { $0.facetMetadata().tags }.filter {
        libraryEraSlot($0).map { textEquals($0.label, time) } ?? false
      })
}

extension ListRule {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.field == rhs.field
      && lhs.`operator` == rhs.`operator`
      && lhs.values.map(textKey) == rhs.values.map(textKey)
      && lhs.low == rhs.low
      && lhs.high == rhs.high
      && lhs.unit == rhs.unit
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.field)
    hasher.combine(self.`operator`)
    hasher.combine(self.values.map(textKey))
    hasher.combine(self.low)
    hasher.combine(self.high)
    hasher.combine(self.unit)
  }
}
