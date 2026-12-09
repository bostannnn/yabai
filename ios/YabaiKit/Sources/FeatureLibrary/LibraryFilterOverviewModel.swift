import CoreModel
import Foundation
import YabaiUI

struct LibraryFilterTiles: Hashable, Sendable, ModelCopying {
  var tiles: [LibraryFilterChipOption]
  var moreCount: Int
  var moreNames: [String]
  init(tiles: [LibraryFilterChipOption], moreCount: Int, moreNames: [String]) {
    self.tiles = tiles
    self.moreCount = moreCount
    self.moreNames = moreNames
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.tiles == rhs.tiles && lhs.moreCount == rhs.moreCount
      && lhs.moreNames.map(textKey) == rhs.moreNames.map(textKey)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(tiles)
    hasher.combine(moreCount)
    hasher.combine(moreNames.map(textKey))
  }
}
struct LibraryFilterTimelineRow: Hashable, Sendable, ModelCopying {
  var value: String
  var count: Int?
  var selected: Bool
  var period: Bool
  init(value: String, count: Int?, selected: Bool, period: Bool) {
    self.value = value
    self.count = count
    self.selected = selected
    self.period = period
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.value) == textKey(rhs.value) && lhs.count == rhs.count
      && lhs.selected == rhs.selected && lhs.period == rhs.period
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(value))
    hasher.combine(count)
    hasher.combine(selected)
    hasher.combine(period)
  }
}

internal func libraryFilterSectionOptions(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets,
  libraryTitlesById: ModelStringMap<String>, limit: Int
) throws -> [LibraryFilterChipOption] {
  switch panel {
  case .ReadingStatus, .Format, .Location:
    return libraryFilterChipOptions(panel: panel, state: state, facets: facets)
  default:
    return try libraryFilterTopChips(
      panel: panel, state: state, facets: facets, limit: limit, libraryTitlesById: libraryTitlesById
    )
  }
}
internal func libraryFilterTiles(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets,
  libraryTitlesById: ModelStringMap<String>, maxTiles: Int
) throws -> LibraryFilterTiles {
  let all = try libraryFilterSectionOptions(
    panel: panel, state: state, facets: facets, libraryTitlesById: libraryTitlesById,
    limit: Int(Int32.max))
  if panel == .Mood || all.count <= maxTiles {
    return LibraryFilterTiles(tiles: all, moreCount: 0, moreNames: [])
  }
  guard maxTiles >= 1 else { throw LibraryNumberError.invalidRange }
  let shown = distinctBy(Array(all.prefix(maxTiles - 1)) + all.filter(\.selected)) {
    textKey($0.key)
  }
  let rest = all.filter { option in !shown.contains { textEquals($0.key, option.key) } }
  return LibraryFilterTiles(
    tiles: shown, moreCount: rest.count, moreNames: rest.prefix(2).map(\.label))
}
internal func libraryFilterLetters(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets,
  libraryTitlesById: ModelStringMap<String>
) -> ModelStringSet {
  // Clearing just this panel preserves selections in the other panels.
  let cleared = state.visibleInPanels(LibraryFilterPanel.allCases.filter { $0 != panel })
  return ModelStringSet(
    libraryFacetPageGroups(
      panel: panel, state: cleared, facets: facets, libraryTitlesById: libraryTitlesById
    ).map(\.title))
}
internal func libraryFilterTimelineRows(state: LibraryFilterState, facets: LibraryFilterFacets)
  -> [LibraryFilterTimelineRow]
{
  let counts = facets.counts.isEmpty ? nil : facets.counts.times
  let picked = ModelStringSet(state.times.map(rootLower))
  let values = distinctBy(facets.times + Array(state.times)) { textKey(rootLower($0)) }
  let placed = values.map { value -> (LibraryFilterTimelineRow, Double?) in
    let pile = libraryEraPile(value)
    let century = libraryWholeCenturyOrder(label: value)
    let row = LibraryFilterTimelineRow(
      value: value, count: counts?[rootLower(value)], selected: picked.contains(rootLower(value)),
      period: pile == nil && century == nil)
    return (row, pile.map { Double($0.order) } ?? century ?? libraryNamedPeriodOrder(label: value))
  }
  let known = placed.filter { $0.1 != nil }.sorted {
    if $0.1 != $1.1 { return ($0.1 ?? 0) < ($1.1 ?? 0) }
    return textLess(rootLower($0.0.value), rootLower($1.0.value))
  }.map(\.0)
  let unknown = placed.filter { $0.1 == nil }.map(\.0).sorted {
    if ($0.count ?? 0) != ($1.count ?? 0) { return ($0.count ?? 0) > ($1.count ?? 0) }
    return textLess(rootLower($0.value), rootLower($1.value))
  }
  return known + unknown
}
internal func libraryNamedPeriodOrder(label: String) -> Double? {
  guard let year = NamedPeriodStartYears[rootLower(trimmed(label))] else { return nil }
  if year >= 1900 { return 2000 + Double(year / 10 * 10) + 0.5 }
  if year >= 1500 { return 1000 + Double(year / 100 + 1) + 0.5 }
  if year >= 1400 { return 300.5 }
  if year >= 500 { return 200.5 }
  return 100.5
}
internal func libraryWholeCenturyOrder(label: String) -> Double? {
  guard
    let groups = regexGroups(#"([0-9]{1,2})(?:st|nd|rd|th) century"#, rootLower(trimmed(label))),
    let century = groups.last.flatMap(kotlinIntOrNull)
  else { return nil }
  let first = (century - 1) * 100
  return first >= 1900 ? 2000 + Double(first) - 0.5 : 1000 + Double(century) - 0.5
}
internal enum LibraryLengthBucket: CaseIterable, Hashable, Sendable {
  case Short, Medium, Long, VeryLong
  var label: String {
    switch self {
    case .Short: "Short"
    case .Medium: "Medium"
    case .Long: "Long"
    case .VeryLong: "Very long"
    }
  }
  var min: Int {
    switch self {
    case .Short: 0
    case .Medium: 150
    case .Long: 300
    case .VeryLong: 500
    }
  }
  var max: Int? {
    switch self {
    case .Short: 149
    case .Medium: 299
    case .Long: 499
    case .VeryLong: nil
    }
  }
  var pagesLabel: String {
    switch self {
    case .Short: "under 150"
    case .Medium: "150–299"
    case .Long: "300–499"
    case .VeryLong: "500 and more"
    }
  }
  func count(histogram: LibraryPageHistogram) throws -> Int {
    var result = 0
    for (index, count) in histogram.bars.enumerated() {
      guard LibraryPageStops.indices.contains(index) else { throw LibraryNumberError.invalidRange }
      let start = LibraryPageStops[index]
      if start >= min && (max == nil || start <= (max ?? 0)) { result += count }
    }
    return result
  }
}
internal func libraryLengthBuckets(range: LibraryPageRange?) -> ModelOrderedSet<
  LibraryLengthBucket
>? {
  guard let range, range.min != nil || range.max != nil else { return [] }
  let entries = LibraryLengthBucket.allCases
  guard let first = entries.firstIndex(where: { $0.min == (range.min ?? 0) }),
    let last = entries.firstIndex(where: { $0.max == range.max }), last >= first
  else { return nil }
  return ModelOrderedSet(entries[first...last])
}
internal func libraryLengthRangeToggling(range: LibraryPageRange?, bucket: LibraryLengthBucket)
  -> LibraryPageRange?
{
  let next = (libraryLengthBuckets(range: range) ?? []).toggle(bucket)
  let ordered = LibraryLengthBucket.allCases.filter { next.contains($0) }
  guard let first = ordered.first, let last = ordered.last else { return nil }
  return LibraryPageRange(
    min: first.min > 0 ? first.min : nil, max: last.max,
    includeUnknown: range?.includeUnknown ?? false)
}

private let NamedPeriodStartYears: ModelStringMap<Int> = [
  "heian period": 794,
  "crusades": 1096,
  "hundred years' war": 1337,
  "tudor era": 1485,
  "elizabethan era": 1558,
  "edo period": 1603,
  "thirty years' war": 1618,
  "georgian era": 1714,
  "enlightenment": 1715,
  "industrial revolution": 1760,
  "american revolution": 1775,
  "french revolution": 1789,
  "napoleonic wars": 1803,
  "regency era": 1811,
  "victorian era": 1837,
  "american civil war": 1861,
  "reconstruction era": 1865,
  "wild west": 1865,
  "meiji era": 1868,
  "gilded age": 1870,
  "belle époque": 1871,
  "belle epoque": 1871,
  "edwardian era": 1901,
  "world war i": 1914,
  "first world war": 1914,
  "russian revolution": 1917,
  "russian civil war": 1918,
  "interwar period": 1919,
  "roaring twenties": 1920,
  "jazz age": 1920,
  "soviet era": 1922,
  "great depression": 1929,
  "spanish civil war": 1936,
  "world war ii": 1939,
  "second world war": 1939,
  "holocaust": 1941,
  "cold war": 1947,
  "korean war": 1950,
  "vietnam war": 1955,
  "space age": 1957,
  "perestroika": 1985,
]
