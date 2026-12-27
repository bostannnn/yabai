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

let OpenValueLimit = 6
private let RankedOncePanels: Set<LibraryFilterPanel> = [.Library, .Language, .Mood]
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
    return !values.contains { caseInsensitiveCompare($0, country) == 0 }
      || picked.holdsName(value) && !picked.holdsName(country)
  }.sorted(by: byCount)
  let shown = distinctText(Array(tops.prefix(limit)) + tops.filter { picked.holdsName($0) }).sorted(
    by: byCount)
  return shown.flatMap { value in
    let row = LibraryFilterPlaceRow(
      value: value, count: countOf(value), selected: picked.holdsName(value), city: false)
    if !picked.holdsName(value) { return [row] }
    return [row]
      + values.filter { city in libraryPlaceCountry(city).map { caseInsensitiveCompare($0, value) == 0 } ?? false }
      .sorted(by: byCount).map { city in
        LibraryFilterPlaceRow(
          value: city, count: countOf(city), selected: picked.holdsName(city), city: true)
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
  if !RankedOncePanels.contains(panel) {
    values.sort { a, b in
      let ac = counts?.countOf(panel, a) ?? 0
      let bc = counts?.countOf(panel, b) ?? 0
      return ac == bc ? textLess(rootLower(a), rootLower(b)) : ac > bc
    }
  }
  return distinctText(Array(values.prefix(limit)) + values.filter { selected.holds($0, in: panel) }).map {
    value in
    LibraryFilterChipOption(
      key: rootLower(value),
      label: panel.valueLabel(value: value, libraryTitlesById: libraryTitlesById),
      count: counts?.countOf(panel, value), selected: selected.holds(value, in: panel),
      toggled: state.toggling(panel: panel, value: value))
  }
}
internal func libraryFilterFindGroups(
  query: String, panels: [LibraryFilterPanel], state: LibraryFilterState,
  facets: LibraryFilterFacets, libraryTitlesById: ModelStringMap<String>, perSection: Int = 8
) throws -> [LibraryFilterFindGroup] {
  let needle = trimmed(query)
  if needle.isEmpty { return [] }
  return try panels.filter(\.opensAsPage).compactMap { panel in
    guard perSection >= 0 else { throw LibraryNumberError.invalidRange }
    return try LibraryFindOrder(panel, state, facets, libraryTitlesById).matches(needle, limit: perSection, cancellable: false)
  }
}

struct LibraryFindOrder: Sendable {
  let panel: LibraryFilterPanel
  let ranked: [LibraryFacetPageValue]

  init(_ panel: LibraryFilterPanel, _ state: LibraryFilterState, _ facets: LibraryFilterFacets,
       _ titles: ModelStringMap<String>) {
    self.panel = panel
    let counts = facets.counts.isEmpty ? nil : facets.counts
    let selected = state.selectedValues(panel: panel)
    ranked = distinctBy(facets.values(panel: panel) + Array(selected)) {
      textKey(rootLower($0))
    }.map { value in
      LibraryFacetPageValue(value: value, label: panel.valueLabel(value: value, libraryTitlesById: titles),
                            count: counts?.countOf(panel, value), selected: selected.holds(value, in: panel))
    }.sorted {
      if $0.selected != $1.selected { return $0.selected }
      if ($0.count ?? 0) != ($1.count ?? 0) { return ($0.count ?? 0) > ($1.count ?? 0) }
      return textLess(rootLower($0.label), rootLower($1.label))
    }
  }

  func matches(_ needle: String, limit: Int = 8, cancellable: Bool = true) throws -> LibraryFilterFindGroup? {
    var matches: [LibraryFilterFindMatch] = []
    for (index, row) in ranked.enumerated() {
      if matches.count == limit { break }
      if cancellable && index.isMultiple(of: 128) { try Task.checkCancellation() }
      guard let start = wordStartMatch(row.label, needle) else { continue }
      matches.append(.init(panel: panel, value: row.value, label: row.label, count: row.count,
                           selected: row.selected, matchStart: start, matchEnd: start + needle.utf16.count))
    }
    return matches.isEmpty ? nil : LibraryFilterFindGroup(panel: panel, matches: matches)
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

extension ModelStringSet {
  func holds(_ value: String, in panel: LibraryFilterPanel) -> Bool {
    panel == .Library ? contains(value) : holdsName(value)
  }

  func toggleName(_ name: String) -> Self {
    guard holdsName(name) else { return toggle(name) }
    return ModelStringSet(filter { caseInsensitiveCompare($0, name) != 0 })
  }
}
