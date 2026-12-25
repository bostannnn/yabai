import CoreModel
import Foundation
import YabaiUI

struct LibraryFilterPlaceRow: Hashable, Sendable, ModelCopying {
  var value: String
  var count: Int?
  var selected: Bool
  var city: Bool
  init(value: String, count: Int?, selected: Bool, city: Bool) {
    self.value = value
    self.count = count
    self.selected = selected
    self.city = city
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.value) == textKey(rhs.value) && lhs.count == rhs.count
      && lhs.selected == rhs.selected && lhs.city == rhs.city
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(value))
    hasher.combine(count)
    hasher.combine(selected)
    hasher.combine(city)
  }
}
struct LibraryFilterPileRow: Hashable, Sendable, ModelCopying {
  var value: String
  var count: Int?
  var selected: Bool
  var spines: Int
  var order: Int
  init(value: String, count: Int?, selected: Bool, spines: Int, order: Int) {
    self.value = value
    self.count = count
    self.selected = selected
    self.spines = spines
    self.order = order
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.value) == textKey(rhs.value) && lhs.count == rhs.count
      && lhs.selected == rhs.selected && lhs.spines == rhs.spines && lhs.order == rhs.order
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(value))
    hasher.combine(count)
    hasher.combine(selected)
    hasher.combine(spines)
    hasher.combine(order)
  }
}
struct LibraryFilterFindMatch: Hashable, Sendable, ModelCopying {
  var panel: LibraryFilterPanel
  var value: String
  var label: String
  var count: Int?
  var selected: Bool
  var matchStart: Int
  var matchEnd: Int
  init(
    panel: LibraryFilterPanel, value: String, label: String, count: Int?, selected: Bool,
    matchStart: Int, matchEnd: Int
  ) {
    self.panel = panel
    self.value = value
    self.label = label
    self.count = count
    self.selected = selected
    self.matchStart = matchStart
    self.matchEnd = matchEnd
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.panel == rhs.panel && textKey(lhs.value) == textKey(rhs.value)
      && textKey(lhs.label) == textKey(rhs.label) && lhs.count == rhs.count
      && lhs.selected == rhs.selected && lhs.matchStart == rhs.matchStart
      && lhs.matchEnd == rhs.matchEnd
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(panel)
    hasher.combine(textKey(value))
    hasher.combine(textKey(label))
    hasher.combine(count)
    hasher.combine(selected)
    hasher.combine(matchStart)
    hasher.combine(matchEnd)
  }
}
struct LibraryFilterFindGroup: Hashable, Sendable, ModelCopying {
  var panel: LibraryFilterPanel
  var matches: [LibraryFilterFindMatch]
  init(panel: LibraryFilterPanel, matches: [LibraryFilterFindMatch]) {
    self.panel = panel
    self.matches = matches
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.panel == rhs.panel && lhs.matches == rhs.matches
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(panel)
    hasher.combine(matches)
  }
}

internal let PlaceRowLimit = 6
internal func libraryFilterPlaceRows(
  state: LibraryFilterState, facets: LibraryFilterFacets, limit: Int = PlaceRowLimit
) throws -> [LibraryFilterPlaceRow] {
  guard limit >= 0 else { throw LibraryNumberError.invalidRange }
  let counts = facets.counts.isEmpty ? nil : facets.counts.places
  let countOf = { (value: String) in counts?[rootLower(value)] }
  let values = distinctBy(facets.places + Array(state.places)) { textKey(rootLower($0)) }
  let picked = state.places
  let byCount = { (a: String, b: String) in
    let ac = countOf(a) ?? 0
    let bc = countOf(b) ?? 0
    return ac == bc ? textLess(rootLower(a), rootLower(b)) : ac > bc
  }
  let tops = values.filter { value in
    guard let country = libraryPlaceCountry(value) else { return true }
    return !values.contains { textEquals($0, country) }
      || picked.contains(value) && !picked.contains(country)
  }.sorted(by: byCount)
  let shown = distinctText(Array(tops.prefix(limit)) + tops.filter { picked.contains($0) }).sorted(
    by: byCount)
  return shown.flatMap { value in
    let row = LibraryFilterPlaceRow(
      value: value, count: countOf(value), selected: picked.contains(value), city: false)
    if !picked.contains(value) { return [row] }
    return [row]
      + values.filter { city in libraryPlaceCountry(city).map { textEquals($0, value) } ?? false }
      .sorted(by: byCount).map { city in
        LibraryFilterPlaceRow(
          value: city, count: countOf(city), selected: picked.contains(city), city: true)
      }
  }
}
internal func libraryFilterTopChips(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets, limit: Int,
  libraryTitlesById: ModelStringMap<String> = [:]
) throws -> [LibraryFilterChipOption] {
  guard limit >= 0 else { throw LibraryNumberError.invalidRange }
  let counts = facets.counts.isEmpty ? nil : facets.counts
  let selected = state.selectedValues(panel: panel)
  var values = distinctBy(facets.values(panel: panel) + Array(selected)) { textKey(rootLower($0)) }
  if ![LibraryFilterPanel.Library, .Language, .Mood].contains(panel) {
    values.sort { a, b in
      let ac = counts?.countOf(panel, a) ?? 0
      let bc = counts?.countOf(panel, b) ?? 0
      return ac == bc ? textLess(rootLower(a), rootLower(b)) : ac > bc
    }
  }
  return distinctText(Array(values.prefix(limit)) + values.filter { selected.contains($0) }).map {
    value in
    LibraryFilterChipOption(
      key: rootLower(value),
      label: panel.valueLabel(value: value, libraryTitlesById: libraryTitlesById),
      count: counts?.countOf(panel, value), selected: selected.contains(value),
      toggled: state.toggling(panel: panel, value: value))
  }
}
extension LibraryFilterPanel {
  internal var topChipLimit: Int {
    switch self {
    case .Library: 6
    case .Language: 5
    case .Tag: 8
    case .Genre: 10
    default: 20
    }
  }
}
internal func libraryFilterTopValuesLine(
  panel: LibraryFilterPanel, facets: LibraryFilterFacets, libraryTitlesById: ModelStringMap<String>,
  limit: Int = 3
) throws -> String? {
  guard !facets.counts.isEmpty else { return nil }
  guard limit >= 0 else { throw LibraryNumberError.invalidRange }
  let values = facets.values(panel: panel).map { ($0, facets.counts.countOf(panel, $0)) }.filter {
    $0.1 > 0
  }.sorted {
    $0.1 == $1.1 ? textLess(rootLower($0.0), rootLower($1.0)) : $0.1 > $1.1
  }.prefix(limit)
  guard !values.isEmpty else { return nil }
  return values.map {
    "\(panel.valueLabel(value: $0.0, libraryTitlesById: libraryTitlesById)) \(appCount(Int32(clamping: $0.1)))"
  }.joined(separator: " · ")
}
internal func libraryFilterFindGroups(
  query: String, panels: [LibraryFilterPanel], state: LibraryFilterState,
  facets: LibraryFilterFacets, libraryTitlesById: ModelStringMap<String>, perSection: Int = 8
) throws -> [LibraryFilterFindGroup] {
  let needle = trimmed(query)
  if needle.isEmpty { return [] }
  let counts = facets.counts.isEmpty ? nil : facets.counts
  return try panels.filter(\.opensAsPage).compactMap { panel in
    guard perSection >= 0 else { throw LibraryNumberError.invalidRange }
    let selected = state.selectedValues(panel: panel)
    let matches = distinctBy(facets.values(panel: panel) + Array(selected)) {
      textKey(rootLower($0))
    }.compactMap { value -> LibraryFilterFindMatch? in
      let label = panel.valueLabel(value: value, libraryTitlesById: libraryTitlesById)
      guard let start = wordStartMatch(label, needle) else { return nil }
      return LibraryFilterFindMatch(
        panel: panel, value: value, label: label, count: counts?.countOf(panel, value),
        selected: selected.contains(value), matchStart: start, matchEnd: start + needle.utf16.count)
    }.sorted {
      if $0.selected != $1.selected { return $0.selected }
      if ($0.count ?? 0) != ($1.count ?? 0) { return ($0.count ?? 0) > ($1.count ?? 0) }
      return textLess(rootLower($0.label), rootLower($1.label))
    }.prefix(perSection)
    return matches.isEmpty ? nil : LibraryFilterFindGroup(panel: panel, matches: Array(matches))
  }
}
private func wordStartMatch(_ label: String, _ needle: String) -> Int? {
  let units = Array(label.utf16)
  var start = 0
  while let index = libraryCaseInsensitiveIndex(label, needle, start: start) {
    if index == 0 { return index }
    if let scalar = UnicodeScalar(units[index - 1]) {
      if !CharacterSet.letters.contains(scalar) && scalar.properties.numericType != .decimal {
        return index
      }
    } else {
      return index
    }
    start = index + 1
  }
  return nil
}
internal func libraryFilterReadingStatus(progress: ItemProgressSummary?) -> LibraryReadingStatus {
  guard let progress else { return .NOT_STARTED }
  if progress.isComplete { return .FINISHED }
  return progress.hasStarted ? .IN_PROGRESS : .NOT_STARTED
}
