import CoreCommon
import CoreModel
import Foundation

private let seriesUnreadFirstKey = "library_series_unread_first"

extension PreferencesSnapshot {
  internal func toLibraryBrowsePreferences() -> LibraryBrowsePreferences {
    decodeLibraryPreferences(string: string, integer: int, boolean: boolean)
  }
}
internal func loadStartupLibraryBrowsePreferences(startupPreferences: any StartupPreferences)
  -> LibraryBrowsePreferences
{
  decodeLibraryPreferences(
    string: startupPreferences.getString, integer: startupPreferences.getInt,
    boolean: startupPreferences.getBoolean)
}
private func decodeLibraryPreferences(
  string: (String) -> String?, integer: (String) -> Int32?, boolean: (String) -> Bool?
) -> LibraryBrowsePreferences {
  var result = LibraryBrowsePreferences()
  for source in SourceType.allCases {
    let filters = decodeFilterState(source, string)
    if !filters.isEmpty { result.filtersBySource[source] = filters }
    if let raw = string(storageKey("sort_mode", source)),
      let mode: LibrarySortMode = enumValue(raw), mode != defaultLibrarySortMode
    {
      result.sortsBySource[source] = mode
    }
    if boolean(storageKey("sort_reversed", source)) == true { result.sortReversedBySource[source] = true }
    result.filterPanelsBySource[source] = decodePanels(
      source, string(storageKey("filter_panels", source)),
      string(storageKey("filter_panels_known", source)))
  }
  result.gridCellSizeDp = sanitizeLibraryGridCellSizeDp(
    value: Int(integer("library_grid_cell_size_dp") ?? Int32(defaultLibraryGridCellSizeDp)))
  result.seriesUnreadFirst = boolean(seriesUnreadFirstKey) ?? true
  result.fadeReadItems = boolean("library_fade_read_items") ?? false
  result.coverAsPrinted = boolean("library_cover_as_printed") ?? false
  return result
}
private func storageKey(_ name: String, _ source: SourceType) -> String {
  "library_\(name)_\(rootLower(source.rawValue))"
}
private func enumValue<T: CaseIterable & RawRepresentable>(_ raw: String) -> T?
where T.RawValue == String {
  T.allCases.first { textEquals($0.rawValue, raw) }
}
private func decodeEnums<T: CaseIterable & RawRepresentable & Hashable & Sendable>(_ value: String?)
  -> ModelOrderedSet<T> where T.RawValue == String
{
  ModelOrderedSet(decodeValues(value).compactMap { enumValue(decodeValue($0)) })
}
private func decodeStrings(_ value: String?) -> ModelStringSet {
  ModelStringSet(decodeValues(value).map(decodeValue).filter { nonblank($0) != nil })
}
private func decodeValues(_ value: String?) -> [String] {
  (value?.components(separatedBy: ",") ?? []).filter { nonblank($0) != nil }
}
private func decodeOrderedValues(_ value: String?) -> [String] {
  distinctText(decodeValues(value).map(decodeValue).map(trimmed).filter { !$0.isEmpty })
}
private func encodeValue(_ value: String) -> String {
  Data(value.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-", options: .literal)
    .replacingOccurrences(of: "/", with: "_", options: .literal).replacingOccurrences(
      of: "=", with: "", options: .literal)
}
private func decodeValue(_ value: String) -> String {
  // Java's URL decoder rejects the standard alphabet and whitespace, but accepts missing padding.
  guard
    value.utf8.allSatisfy({
      (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0)
        || [45, 95, 61].contains($0)
    }), value.utf8.count % 4 != 1
  else { return "" }
  let normalized = value.replacingOccurrences(of: "-", with: "+", options: .literal)
    .replacingOccurrences(of: "_", with: "/", options: .literal)
  if value.contains("="), value.utf8.count % 4 != 0 { return "" }
  guard
    let data = Data(
      base64Encoded: normalized + String(repeating: "=", count: (4 - normalized.utf8.count % 4) % 4)
    )
  else { return "" }
  return String(decoding: data, as: UTF8.self)
}
private func encodeValues(_ values: some Sequence<String>) -> String? {
  let normalized = distinctBy(values.map(trimmed).filter { !$0.isEmpty }) { textKey(rootLower($0)) }
    .sorted { caseInsensitiveCompare($0, $1) < 0 }
  return normalized.isEmpty ? nil : normalized.map(encodeValue).joined(separator: ",")
}
private func encodeOrderedValues(_ values: [String], defaults: [String]) -> String? {
  let normalized = distinctText(values.map(trimmed).filter { !$0.isEmpty })
  return normalized.isEmpty || normalized.map(textKey) == defaults.map(textKey)
    ? nil : normalized.map(encodeValue).joined(separator: ",")
}
private let PanelsBeforePlacesAndTimes: ModelStringSet = [
  "Format", "Library", "Location", "ReadingStatus", "Pages", "Author", "Series", "Publisher",
  "Genre", "Tag", "Language",
]
private func encodedKnownFilterPanels() -> String {
  LibraryFilterPanel.allCases.map { encodeValue($0.rawValue) }.joined(separator: ",")
}
private func decodePanels(_ source: SourceType, _ value: String?, _ knownValue: String?)
  -> [LibraryFilterPanel]?
{
  let names = decodeOrderedValues(value)
  if names.isEmpty { return nil }
  let decoded = ModelStringSet(decodeOrderedValues(knownValue))
  let known = decoded.isEmpty ? PanelsBeforePlacesAndTimes : decoded
  let panels = resolveLibraryFilterPanels(
    sourceType: source,
    preferredPanels: libraryFilterPanelsWithNew(
      saved: names.compactMap { enumValue($0) },
      defaults: defaultVisibleLibraryFilterPanels(source), knownNames: known))
  return panels == defaultVisibleLibraryFilterPanels(source) ? nil : panels
}
internal func libraryFilterPanelsWithNew(
  saved: [LibraryFilterPanel], defaults: [LibraryFilterPanel], knownNames: ModelStringSet
) -> [LibraryFilterPanel] {
  var panels = Array(ModelOrderedSet(saved))
  for (index, panel) in defaults.enumerated() {
    if panels.contains(panel) || knownNames.contains(panel.rawValue) { continue }
    let before = defaults.prefix(index).last { panels.contains($0) }
    let insertion = before.flatMap { panels.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
    panels.insert(panel, at: insertion)
  }
  return panels
}

private func decodeFilterState(_ source: SourceType, _ string: (String) -> String?)
  -> LibraryFilterState
{
  LibraryFilterState(
    formats: decodeEnums(string(storageKey("filter_formats", source))),
    libraries: decodeStrings(string(storageKey("filter_libraries", source))),
    fileLocations: decodeEnums(string(storageKey("filter_file_locations", source))),
    readingStatuses: decodeEnums(string(storageKey("filter_reading_statuses", source))),
    pages: decodeLibraryPageRange(value: string(storageKey("filter_pages", source))),
    authors: decodeStrings(string(storageKey("filter_authors", source))),
    series: decodeStrings(string(storageKey("filter_series", source))),
    publishers: decodeStrings(string(storageKey("filter_publishers", source))),
    genres: decodeStrings(string(storageKey("filter_genres", source))),
    tags: decodeStrings(string(storageKey("filter_tags", source))),
    languages: decodeStrings(string(storageKey("filter_languages", source))),
    places: decodeStrings(string(storageKey("filter_places", source))),
    times: decodeStrings(string(storageKey("filter_times", source))),
    moods: decodeStrings(string(storageKey("filter_moods", source)))
  )
}
extension MutablePreferences {
  internal mutating func writeFilterState(sourceType: SourceType, filters: LibraryFilterState) {
    self[storageKey("filter_formats", sourceType)] = encodeValues(filters.formats.map(\.rawValue))
      .map(PreferenceValue.string)
    self[storageKey("filter_libraries", sourceType)] = encodeValues(filters.libraries).map(
      PreferenceValue.string)
    self[storageKey("filter_file_locations", sourceType)] = encodeValues(
      filters.fileLocations.map(\.rawValue)
    ).map(PreferenceValue.string)
    self[storageKey("filter_reading_statuses", sourceType)] = encodeValues(
      filters.readingStatuses.map(\.rawValue)
    ).map(PreferenceValue.string)
    self[storageKey("filter_pages", sourceType)] = encodeLibraryPageRange(range: filters.pages).map(
      PreferenceValue.string)
    self[storageKey("filter_authors", sourceType)] = encodeValues(filters.authors).map(
      PreferenceValue.string)
    self[storageKey("filter_series", sourceType)] = encodeValues(filters.series).map(
      PreferenceValue.string)
    self[storageKey("filter_publishers", sourceType)] = encodeValues(filters.publishers).map(
      PreferenceValue.string)
    self[storageKey("filter_genres", sourceType)] = encodeValues(filters.genres).map(
      PreferenceValue.string)
    self[storageKey("filter_tags", sourceType)] = encodeValues(filters.tags).map(
      PreferenceValue.string)
    self[storageKey("filter_languages", sourceType)] = encodeValues(filters.languages).map(
      PreferenceValue.string)
    self[storageKey("filter_places", sourceType)] = encodeValues(filters.places).map(
      PreferenceValue.string)
    self[storageKey("filter_times", sourceType)] = encodeValues(filters.times).map(
      PreferenceValue.string)
    self[storageKey("filter_moods", sourceType)] = encodeValues(filters.moods).map(
      PreferenceValue.string)
  }
  internal mutating func writeSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool = false) {
    self[storageKey("sort_reversed", sourceType)] = reversed ? .boolean(true) : nil
    self[storageKey("sort_mode", sourceType)] =
      sortMode == defaultLibrarySortMode ? nil : .string(sortMode.rawValue)
  }
  internal mutating func writeFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) {
    let encoded = encodeOrderedValues(
      panels.map(\.rawValue),
      defaults: defaultVisibleLibraryFilterPanels(sourceType).map(\.rawValue))
    self[storageKey("filter_panels", sourceType)] = encoded.map(PreferenceValue.string)
    self[storageKey("filter_panels_known", sourceType)] =
      encoded == nil ? nil : .string(encodedKnownFilterPanels())
  }
  internal mutating func writeGridCellSizeDp(gridCellSizeDp: Int) {
    let size = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp)
    self["library_grid_cell_size_dp"] =
      size == defaultLibraryGridCellSizeDp ? nil : .int(Int32(size))
  }
  internal mutating func writeSeriesUnreadFirst(_ unreadFirst: Bool) {
    self[seriesUnreadFirstKey] = unreadFirst ? nil : .boolean(false)
  }
  internal mutating func writeFadeReadItems(fadeReadItems: Bool) {
    self["library_fade_read_items"] = fadeReadItems ? .boolean(true) : nil
  }
  internal mutating func writeCoverAsPrinted(coverAsPrinted: Bool) {
    self["library_cover_as_printed"] = coverAsPrinted ? .boolean(true) : nil
  }
}
internal func writeStartupLibraryBrowsePreferences(
  startupPreferences: any StartupPreferences, preferences: LibraryBrowsePreferences
) {
  var edit = StartupPreferencesEdit()
  func string(_ key: String, _ value: String?) {
    edit.changes.append(value.map { .putString(key: key, value: $0) } ?? .remove(key: key))
  }
  for source in SourceType.allCases {
    let filters = preferences.filtersBySource[source] ?? LibraryFilterState()
    string(storageKey("filter_formats", source), encodeValues(filters.formats.map(\.rawValue)))
    string(storageKey("filter_libraries", source), encodeValues(filters.libraries))
    string(
      storageKey("filter_file_locations", source),
      encodeValues(filters.fileLocations.map(\.rawValue)))
    string(
      storageKey("filter_reading_statuses", source),
      encodeValues(filters.readingStatuses.map(\.rawValue)))
    string(storageKey("filter_pages", source), encodeLibraryPageRange(range: filters.pages))
    string(storageKey("filter_authors", source), encodeValues(filters.authors))
    string(storageKey("filter_series", source), encodeValues(filters.series))
    string(storageKey("filter_publishers", source), encodeValues(filters.publishers))
    string(storageKey("filter_genres", source), encodeValues(filters.genres))
    string(storageKey("filter_tags", source), encodeValues(filters.tags))
    string(storageKey("filter_languages", source), encodeValues(filters.languages))
    string(storageKey("filter_places", source), encodeValues(filters.places))
    string(storageKey("filter_times", source), encodeValues(filters.times))
    string(storageKey("filter_moods", source), encodeValues(filters.moods))
    let reversedKey = storageKey("sort_reversed", source)
    edit.changes.append(preferences.sortReversedBySource[source] == true
      ? .putBoolean(key: reversedKey, value: true) : .remove(key: reversedKey))
    let sort = preferences.sortsBySource[source]
    string(storageKey("sort_mode", source), sort == defaultLibrarySortMode ? nil : sort?.rawValue)
    let panels = preferences.filterPanelsBySource[source]
    string(
      storageKey("filter_panels", source),
      encodeOrderedValues(
        panels?.map(\.rawValue) ?? [],
        defaults: defaultVisibleLibraryFilterPanels(source).map(\.rawValue)))
    string(
      storageKey("filter_panels_known", source), panels == nil ? nil : encodedKnownFilterPanels())
  }
  let size = sanitizeLibraryGridCellSizeDp(value: preferences.gridCellSizeDp)
  edit.changes.append(
    size == defaultLibraryGridCellSizeDp
      ? .remove(key: "library_grid_cell_size_dp")
      : .putInt(key: "library_grid_cell_size_dp", value: Int32(size)))
  edit.changes.append(
    preferences.fadeReadItems
      ? .putBoolean(key: "library_fade_read_items", value: true)
      : .remove(key: "library_fade_read_items"))
  edit.changes.append(
    preferences.coverAsPrinted
      ? .putBoolean(key: "library_cover_as_printed", value: true)
      : .remove(key: "library_cover_as_printed"))
  edit.changes.append(preferences.seriesUnreadFirst
    ? .remove(key: seriesUnreadFirstKey) : .putBoolean(key: seriesUnreadFirstKey, value: false))
  startupPreferences.commit(edit)
}
