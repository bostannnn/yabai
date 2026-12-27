import CoreModel
import Foundation
import YabaiUI

struct LibraryFilterChipOption: Hashable, Sendable, ModelCopying {
  var key: String
  var label: String
  var count: Int?
  var selected: Bool
  var available: Bool { selected || count != 0 }
  var toggled: LibraryFilterState
  init(key: String, label: String, count: Int?, selected: Bool, toggled: LibraryFilterState) {
    self.key = key
    self.label = label
    self.count = count
    self.selected = selected
    self.toggled = toggled
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.key) == textKey(rhs.key) && textKey(lhs.label) == textKey(rhs.label)
      && lhs.count == rhs.count && lhs.selected == rhs.selected && lhs.toggled == rhs.toggled
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(key))
    hasher.combine(textKey(label))
    hasher.combine(count)
    hasher.combine(selected)
    hasher.combine(toggled)
  }
}
struct LibraryFacetPageValue: Hashable, Sendable, ModelCopying {
  var value: String
  var label: String
  var count: Int?
  var selected: Bool
  init(value: String, label: String, count: Int?, selected: Bool) {
    self.value = value
    self.label = label
    self.count = count
    self.selected = selected
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.value) == textKey(rhs.value) && textKey(lhs.label) == textKey(rhs.label)
      && lhs.count == rhs.count && lhs.selected == rhs.selected
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(value))
    hasher.combine(textKey(label))
    hasher.combine(count)
    hasher.combine(selected)
  }
}
struct LibraryFacetPageGroup: Hashable, Sendable, ModelCopying {
  var title: String
  var values: [LibraryFacetPageValue]
  init(title: String, values: [LibraryFacetPageValue]) {
    self.title = title
    self.values = values
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title) && lhs.values == rhs.values
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(title))
    hasher.combine(values)
  }
}

extension LibraryFilterPanel {
  internal var opensAsPage: Bool { ![.ReadingStatus, .Format, .Location, .Pages].contains(self) }
  var findPrompt: String {
    switch self {
    case .Author: "Find an author"
    case .Series: "Find a series"
    case .SetIn: "Find a place"
    case .When: "Find a period"
    case .Tag: "Find a tag"
    default: "Find a \(rootLower(label))"
    }
  }
  internal func valueLabel(value: String, libraryTitlesById: ModelStringMap<String>) -> String {
    self == .Library ? libraryTitlesById[value] ?? value : value
  }
}
extension LibraryFilterState {
  internal func selectedValues(panel: LibraryFilterPanel) -> ModelStringSet {
    switch panel {
    case .Library: libraries
    case .Author: authors
    case .Series: series
    case .Publisher: publishers
    case .Genre: genres
    case .Tag: tags
    case .Language: languages
    case .SetIn: places
    case .When: times
    case .Mood: moods
    default: []
    }
  }
  internal func toggling(panel: LibraryFilterPanel, value: String) -> Self {
    switch panel {
    case .Library: copy { $0.libraries = $0.libraries.toggle(value) }
    case .Author: copy { $0.authors = $0.authors.toggleName(value) }
    case .Series: copy { $0.series = $0.series.toggleName(value) }
    case .Publisher: copy { $0.publishers = $0.publishers.toggleName(value) }
    case .Genre: copy { $0.genres = $0.genres.toggleName(value) }
    case .Tag: copy { $0.tags = $0.tags.toggleName(value) }
    case .Language: copy { $0.languages = $0.languages.toggleName(value) }
    case .SetIn: copy { $0.places = $0.places.toggleName(value) }
    case .When: copy { $0.times = $0.times.toggleName(value) }
    case .Mood: copy { $0.moods = $0.moods.toggleName(value) }
    default: self
    }
  }
}
extension LibraryFilterFacets {
  internal func values(panel: LibraryFilterPanel) -> [String] {
    switch panel {
    case .Library: libraries
    case .Author: authors
    case .Series: series
    case .Publisher: publishers
    case .Genre: genres
    case .Tag: tags
    case .Language: languages
    case .SetIn: places
    case .When: times
    case .Mood: moods
    default: []
    }
  }
}
internal func libraryFilterChipOptions(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets
) -> [LibraryFilterChipOption] {
  let counts = facets.counts.isEmpty ? nil : facets.counts
  switch panel {
  case .ReadingStatus:
    return LibraryReadingStatus.allCases.map { status in
      LibraryFilterChipOption(
        key: status.rawValue, label: status.label,
        count: counts.map { $0.readingStatuses[status] ?? 0 },
        selected: state.readingStatuses.contains(status),
        toggled: state.copy { $0.readingStatuses = $0.readingStatuses.toggle(status) })
    }
  case .Format:
    let values = ModelOrderedSet(facets.formats + (counts?.formats.keys ?? []) + Array(state.formats))
    return FormatType.allCases.filter { values.contains($0) }.map { format in
      LibraryFilterChipOption(
        key: format.rawValue, label: format.rawValue, count: counts.map { $0.formats[format] ?? 0 },
        selected: state.formats.contains(format),
        toggled: state.copy { $0.formats = $0.formats.toggle(format) })
    }
  case .Location:
    let values = ModelOrderedSet(
      facets.fileLocations + (counts?.fileLocations.keys ?? []) + Array(state.fileLocations))
    return LibraryFileLocation.allCases.filter { values.contains($0) }.map { location in
      LibraryFilterChipOption(
        key: location.rawValue, label: location.label,
        count: counts.map { $0.fileLocations[location] ?? 0 },
        selected: state.fileLocations.contains(location),
        toggled: state.copy { $0.fileLocations = $0.fileLocations.toggle(location) })
    }
  default: return []
  }
}
internal func libraryFacetSelectionSummary(
  panel: LibraryFilterPanel, state: LibraryFilterState, libraryTitlesById: ModelStringMap<String>
) -> String? {
  let labels = state.selectedValues(panel: panel).map {
    panel.valueLabel(value: $0, libraryTitlesById: libraryTitlesById)
  }.sorted { textLess(rootLower($0), rootLower($1)) }
  guard !labels.isEmpty else { return nil }
  let shown = labels.prefix(2).joined(separator: ", ")
  return labels.count > 2 ? "\(shown) +\(labels.count - 2)" : shown
}
internal func libraryFacetPageGroups(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets,
  libraryTitlesById: ModelStringMap<String>, query: String = ""
) -> [LibraryFacetPageGroup] {
  libraryFacetPageData(panel: panel, state: state, facets: facets, libraryTitlesById: libraryTitlesById, query: query).groups
}

internal func libraryFacetPageData(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets,
  libraryTitlesById: ModelStringMap<String>, query: String = ""
) -> (groups: [LibraryFacetPageGroup], letters: [String]) {
  let order = LibraryFacetOrder(panel: panel, values: facets.values(panel: panel),
                                selected: state.selectedValues(panel: panel), titles: libraryTitlesById)
  return (try? order.groups(state, facets, query: query, cancellable: false)) ?? ([], [])
}

struct LibraryFacetOrder: Sendable {
  let panel: LibraryFilterPanel
  let values: [String]
  let titles: ModelStringMap<String>
  let extras: [String]
  let keys: ModelStringSet
  let sorted: [(value: String, label: String, letter: String)]

  init(panel: LibraryFilterPanel, values: [String], selected: ModelStringSet, titles: ModelStringMap<String>) {
    self.panel = panel
    self.values = values
    self.titles = titles
    let keys = ModelStringSet(values.map(rootLower))
    self.keys = keys
    extras = panel == .Library ? Array(selected) : selected.filter { !keys.contains(rootLower($0)) }
    let label = { panel.valueLabel(value: $0, libraryTitlesById: titles) }
    let letterKey = { (value: String) in panel == .Author ? label(value).authorFacetKey() : label(value) }
    sorted = searchableFacetDisplayValues(
      values: values, selectedValues: selected, valueKey: { rootLower(label($0)) },
      valueLabel: label, letterKey: letterKey
    ).map { value in
      let first = trimmed(letterKey(value)).utf16.first.flatMap(UnicodeScalar.init)
      let letter = first.map { CharacterSet.letters.contains($0) ? rootUpper(String($0)) : "#" } ?? "#"
      return (value, label(value), letter)
    }
  }

  func matches(_ values: [String], _ selected: ModelStringSet, _ titles: ModelStringMap<String>) -> Bool {
    guard self.values.count == values.count, panel != .Library || titles == self.titles else { return false }
    let shared = self.values.withUnsafeBufferPointer { left in
      values.withUnsafeBufferPointer { right in left.baseAddress == right.baseAddress }
    }
    guard shared || self.values.elementsEqual(values, by: textEquals) else { return false }
    if panel == .Library { return extras.elementsEqual(selected, by: textEquals) }
    return extras.elementsEqual(selected.filter { !keys.contains(rootLower($0)) }, by: textEquals)
  }

  func groups(_ state: LibraryFilterState, _ facets: LibraryFilterFacets, query: String, cancellable: Bool = true)
    throws -> (groups: [LibraryFacetPageGroup], letters: [String]) {
    let selected = state.selectedValues(panel: panel)
    let counts = facets.counts.isEmpty ? nil : facets.counts
    let needle = trimmed(query)
    var picked: [LibraryFacetPageValue] = []
    var byLetter = ModelStringMap<[LibraryFacetPageValue]>()
    for (index, row) in sorted.enumerated() {
      if cancellable && index.isMultiple(of: 128) { try Task.checkCancellation() }
      guard needle.isEmpty || libraryCaseInsensitiveIndex(row.label, needle) != nil else { continue }
      let value = LibraryFacetPageValue(value: row.value, label: row.label, count: counts?.countOf(panel, row.value),
                                        selected: selected.holds(row.value, in: panel))
      if value.selected {
        picked.append(value)
        // Keep the rail slot even when the last value moves up to Selected.
        if byLetter[row.letter] == nil { byLetter[row.letter] = [] }
      } else {
        byLetter[row.letter, default: []].append(value)
      }
    }
    var groups: [LibraryFacetPageGroup] = []
    if !picked.isEmpty { groups.append(.init(title: SelectedGroupTitle, values: picked)) }
    groups += byLetter.compactMap { $0.value.isEmpty ? nil : LibraryFacetPageGroup(title: $0.key, values: $0.value) }
    return (groups, byLetter.keys)
  }
}
internal func libraryFacetValueCount(
  panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets
) -> Int {
  distinctBy(facets.values(panel: panel) + Array(state.selectedValues(panel: panel))) {
    textKey(rootLower($0))
  }.count
}
internal func libraryFilterMatchingCount(
  state: LibraryFilterState, counts: LibraryFilterFacetCounts
) -> Int? {
  guard !counts.formats.isEmpty else { return nil }
  return counts.formats.filter { state.formats.isEmpty || state.formats.contains($0.key) }.reduce(0)
  { $0 + $1.value }
}
internal func libraryShownItemCount(
  isPaged: Bool, visibleCount: Int, loadedCount: Int, filterState: LibraryFilterState,
  facetCounts: LibraryFilterFacetCounts, totalCount: Int?
) -> Int {
  if !isPaged { return visibleCount }
  if filterState.isEmpty { return totalCount ?? loadedCount }
  return libraryFilterMatchingCount(state: filterState, counts: facetCounts) ?? loadedCount
}
internal func libraryFilterShowingLabel(shownCount: Int, totalCount: Int?) -> String {
  guard let totalCount else { return "Showing \(appCount(Int32(clamping: shownCount)))" }
  if totalCount == 0 { return "No books yet" }
  if shownCount >= totalCount { return "Showing all \(appCount(Int32(clamping: totalCount)))" }
  return
    "Showing \(appCount(Int32(clamping: shownCount))) of \(appCount(Int32(clamping: totalCount)))"
}
internal func libraryFilterShowButtonLabel(shownCount: Int) -> String {
  "Show \(bookCountLabel(count: shownCount))"
}
internal let SelectedGroupTitle = "Selected"
// Search at UTF-16 offsets with Kotlin's simple case-insensitive comparison.
internal func libraryCaseInsensitiveIndex(_ text: String, _ needle: String, start: Int = 0) -> Int?
{
  let units = Array(text.utf16)
  let length = needle.utf16.count
  guard start >= 0, start <= units.count, length <= units.count - start else { return nil }
  for index in start...(units.count - length) {
    if caseInsensitiveCompare(
      String(decoding: units[index..<(index + length)], as: UTF16.self), needle) == 0
    {
      return index
    }
  }
  return nil
}
