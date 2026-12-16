import CoreModel
import FeatureLibrary
import Foundation

public struct SmartListSpec: Hashable, Sendable, ModelCopying {
  public var rules: ListRules
  public var limit: Int?
  public var filter: SmartListFilter?
  public init(rules: ListRules, limit: Int? = nil, filter: SmartListFilter? = nil) {
    self.rules = rules
    self.limit = limit
    self.filter = filter
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.rules == rhs.rules && lhs.limit == rhs.limit && lhs.filter == rhs.filter
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.rules)
    hasher.combine(self.limit)
    hasher.combine(self.filter)
  }
}

public struct SmartListFilter: Hashable, Sendable, ModelCopying {
  public var sourceType: SourceType
  public var filters: LibraryFilterState
  public init(sourceType: SourceType, filters: LibraryFilterState) {
    self.sourceType = sourceType
    self.filters = filters
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.sourceType == rhs.sourceType && lhs.filters == rhs.filters
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.sourceType)
    hasher.combine(self.filters)
  }
}

public let SmartListLimits: [Int?] = [10, 25, 50, nil]
private let FilterLinePrefix = "filter."
extension SmartListSpec {
  public func encode() -> String {
    rules.encode() + (limit.map { "\nlimit=\($0)" } ?? "")
      + (filter.map {
        "\n"
          + $0.encode().components(separatedBy: "\n").map { FilterLinePrefix + $0 }.joined(
            separator: "\n")
      } ?? "")
  }
}
public func decodeSmartListSpec(_ text: String?) throws -> SmartListSpec? {
  if let rules = try decodeListRules(text) {
    let lines = (text ?? "").replacingOccurrences(of: "\r\n", with: "\n", options: .literal)
      .replacingOccurrences(of: "\r", with: "\n", options: .literal).components(separatedBy: "\n")
    let limit = lines.first { literalPrefix($0, "limit=") }.flatMap {
      kotlinIntOrNull(String($0.dropFirst(6)))
    }
    let picks = lines.filter { literalPrefix($0, FilterLinePrefix) }.map {
      String($0.dropFirst(FilterLinePrefix.count))
    }
    return SmartListSpec(
      rules: rules, limit: limit,
      filter: try picks.isEmpty ? nil : decodeSmartListFilter(picks.joined(separator: "\n")))
  }
  return try decodeSmartListFilter(text).map {
    SmartListSpec(rules: $0.filters.toListRules($0.sourceType))
  }
}
public func listRuleContext(
  _ progressByItemId: ModelStringMap<ItemProgressSummary>, _ onDevice: ModelStringSet,
  nowEpochMillis: Int64
) -> ListRuleContext {
  ListRuleContext(
    nowEpochMillis: nowEpochMillis, readingStatus: { readingStatus(progressByItemId[$0.id]) },
    lastReadAtEpochMillis: { item in
      progressByItemId[item.id].flatMap {
        $0.lastReadAtEpochMillis > 0 ? $0.lastReadAtEpochMillis : nil
      }
    }, isDownloaded: { $0.isLocalImport || onDevice.contains($0.id) })
}
public func smartListPool(_ items: [ReadableItem], sourceType: SourceType? = nil) -> [ReadableItem]
{ items.filter { !$0.isSeriesContainer() && (sourceType == nil || $0.sourceType == sourceType) } }
public func smartListEntries(
  _ rules: ListRules, _ pool: [ReadableItem], _ context: ListRuleContext, _ order: UserListOrder,
  _ limit: Int?
) throws -> [UserListEntry] {
  if rules.isEmpty { return [] }
  let sorted = sortEntries(
    pool.filter { rules.matches($0, context) }.map {
      $0.toUserListEntry(position: 0, addedAtEpochMillis: $0.addedAtEpochMillis ?? 0)
    }, order)
  let kept = try limit.map { try takeLists(sorted, $0) } ?? sorted
  return kept.enumerated().map { i, e in e.copy { $0.position = i } }
}
public func smartListRuleCounts(
  _ rules: ListRules, _ pool: [ReadableItem], _ context: ListRuleContext
) -> ModelOrderedMap<ListRule, Int> {
  ModelOrderedMap(
    distinctBy(rules.allRules.filter(\.isComplete), { $0 }).map { rule in
      (rule, pool.filter { rule.matches($0, context) }.count)
    })
}
public func smartListEmptiedBy(
  _ rules: ListRules, _ pool: [ReadableItem], _ context: ListRuleContext
) -> ListsPair<ListRule, Int>? {
  guard rules.matchAll, rules.rules.count + rules.groups.count >= 2,
    !pool.contains(where: { rules.matches($0, context) })
  else { return nil }
  var best: ListsPair<ListRule, Int>?
  for rule in rules.rules {
    var without = rules
    if let i = without.rules.firstIndex(of: rule) { without.rules.remove(at: i) }
    let count = pool.filter { without.matches($0, context) }.count
    if count > (best?.second ?? 0) { best = ListsPair(rule, count) }
  }
  return best
}
extension Array where Element == UserList {
  public func withSmartBooks(
    _ items: [ReadableItem], _ progressByItemId: ModelStringMap<ItemProgressSummary>,
    onDevice: ModelStringSet, nowEpochMillis: Int64 = currentEpochMillis()
  ) throws -> [UserList] {
    if !contains(where: { $0.kind == .Smart && $0.smart != nil }) { return self }
    let pool = smartListPool(items)
    let context = listRuleContext(progressByItemId, onDevice, nowEpochMillis: nowEpochMillis)
    return try map { list in
      guard list.kind == .Smart, let smart = list.smart else { return list }
      let entries = try smartListEntries(smart.rules, pool, context, list.order, smart.limit)
      return list.copy { $0.entries = entries }
    }
  }
}
func readingStatus(_ progress: ItemProgressSummary?) -> LibraryReadingStatus {
  guard let progress else { return .NOT_STARTED }
  return progress.isFinished ? .FINISHED : progress.fraction > 0 ? .IN_PROGRESS : .NOT_STARTED
}
extension SmartListFilter {
  public func encode() -> String {
    var lines = [
      "source=\(sourceType.rawValue)",
      "formats=" + filters.formats.map(\.rawValue).joined(separator: ","),
      "libraries=" + filters.libraries.map(formEncode).joined(separator: ","),
      "locations=" + filters.fileLocations.map(\.rawValue).joined(separator: ","),
      "statuses=" + filters.readingStatuses.map(\.rawValue).joined(separator: ","),
    ]
    if let p = filters.pages {
      lines.append(
        "pages=\(p.min.map(String.init) ?? "")|\(p.max.map(String.init) ?? "")|\(p.includeUnknown)")
    }
    for (key, values) in [
      ("authors", filters.authors), ("series", filters.series), ("publishers", filters.publishers),
      ("genres", filters.genres), ("tags", filters.tags), ("languages", filters.languages),
      ("places", filters.places), ("times", filters.times), ("moods", filters.moods),
    ] { lines.append(key + "=" + values.map(formEncode).joined(separator: ",")) }
    return lines.joined(separator: "\n")
  }
}
public func decodeSmartListFilter(_ text: String?) throws -> SmartListFilter? {
  guard let text, !trimmed(text).isEmpty else { return nil }
  let lines = text.replacingOccurrences(of: "\r\n", with: "\n", options: .literal)
    .replacingOccurrences(of: "\r", with: "\n", options: .literal).components(separatedBy: "\n")
  let fields = ModelStringMap(
    lines.compactMap { line -> (String, String)? in
      guard let r = line.range(of: "=", options: .literal) else { return nil }
      return (String(line[..<r.lowerBound]), String(line[r.upperBound...]))
    })
  guard let source = fields["source"].flatMap(SourceType.init(rawValue:)) else { return nil }
  func values(_ key: String) throws -> ModelStringSet {
    ModelStringSet(
      try (fields[key] ?? "").components(separatedBy: ",").filter { !$0.isEmpty }.map(formDecode))
  }
  func enums<T: RawRepresentable & Hashable & Sendable>(_ key: String, _ type: T.Type) throws
    -> ModelOrderedSet<T> where T.RawValue == String
  { ModelOrderedSet(try values(key).compactMap(T.init(rawValue:))) }
  let parts = fields["pages"]?.components(separatedBy: "|")
  let pages = parts.flatMap { p in
    p.count == 3
      ? LibraryPageRange(
        min: kotlinIntOrNull(p[0]), max: kotlinIntOrNull(p[1]),
        includeUnknown: caseInsensitiveCompare(p[2], "true") == 0) : nil
  }
  return try SmartListFilter(
    sourceType: source,
    filters: LibraryFilterState(
      formats: enums("formats", FormatType.self), libraries: values("libraries"),
      fileLocations: enums("locations", LibraryFileLocation.self),
      readingStatuses: enums("statuses", LibraryReadingStatus.self), pages: pages,
      authors: values("authors"), series: values("series"), publishers: values("publishers"),
      genres: values("genres"), tags: values("tags"), languages: values("languages"),
      places: values("places"), times: values("times"), moods: values("moods")))
}
