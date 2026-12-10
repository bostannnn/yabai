import CoreModel
import Observation

/// Codable encodes a single flat string array, in Kotlin enum entries order.
public struct LibraryShelfBrowserSavedForm: Codable, Hashable, Sendable {
  public var strings: [String]
  public init(strings: [String]) { self.strings = strings }
  public init(from decoder: any Decoder) throws {
    strings = try decoder.singleValueContainer().decode([String].self)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.singleValueContainer()
    try c.encode(strings)
  }
  public static func == (a: Self, b: Self) -> Bool {
    a.strings.map(textKey) == b.strings.map(textKey)
  }
  public func hash(into h: inout Hasher) { h.combine(strings.map(textKey)) }
}
public enum LibraryShelfBrowserRestoreError: Error {
  case unknownKind(String)
  case unknownSort(String)
  case incompleteRow
}
@MainActor @Observable public final class LibraryShelfBrowserViewState {
  private var sortModes: [LibraryShelfBrowserKind: ShelfBrowserSortMode]
  private var layouts: [LibraryShelfBrowserKind: Bool]
  public internal(set) var scrolled = false
  internal init(
    sortModes: [LibraryShelfBrowserKind: ShelfBrowserSortMode] = [:],
    listKinds: Set<LibraryShelfBrowserKind> = []
  ) {
    self.sortModes = sortModes
    self.layouts = Dictionary(uniqueKeysWithValues: listKinds.map { ($0, true) })
  }
  internal func sortMode(_ kind: LibraryShelfBrowserKind) -> ShelfBrowserSortMode {
    sortModes[kind] ?? .ShelfOrder
  }
  internal func setSortMode(_ kind: LibraryShelfBrowserKind, _ mode: ShelfBrowserSortMode) {
    sortModes[kind] = mode
  }
  internal func showsList(_ kind: LibraryShelfBrowserKind) -> Bool { layouts[kind] == true }
  internal func setShowsList(_ kind: LibraryShelfBrowserKind, _ showList: Bool) {
    layouts[kind] = showList
  }
  public func save() -> LibraryShelfBrowserSavedForm {
    LibraryShelfBrowserSavedForm(
      strings: LibraryShelfBrowserKind.allCases.flatMap {
        [$0.rawValue, sortMode($0).rawValue, showsList($0) ? "true" : "false"]
      })
  }
  public static func restore(_ saved: LibraryShelfBrowserSavedForm) throws
    -> LibraryShelfBrowserViewState
  {
    let strings = saved.strings
    var sorts: [LibraryShelfBrowserKind: ShelfBrowserSortMode] = [:]
    var lists = Set<LibraryShelfBrowserKind>()
    // Kotlin builds the sort map first, then the list set; duplicate kinds are last-sort/any-true.
    for offset in stride(from: 0, to: strings.count, by: 3) {
      guard offset + 1 < strings.count else { throw LibraryShelfBrowserRestoreError.incompleteRow }
      guard let kind = LibraryShelfBrowserKind(rawValue: strings[offset]) else {
        throw LibraryShelfBrowserRestoreError.unknownKind(strings[offset])
      }
      guard let sort = ShelfBrowserSortMode(rawValue: strings[offset + 1]) else {
        throw LibraryShelfBrowserRestoreError.unknownSort(strings[offset + 1])
      }
      sorts[kind] = sort
    }
    for offset in stride(from: 0, to: strings.count, by: 3) {
      guard offset + 2 < strings.count else { throw LibraryShelfBrowserRestoreError.incompleteRow }
      if caseInsensitiveCompare(strings[offset + 2], "true") == 0,
        let kind = LibraryShelfBrowserKind(rawValue: strings[offset])
      {
        lists.insert(kind)
      }
    }
    return LibraryShelfBrowserViewState(sortModes: sorts, listKinds: lists)
  }
}
internal let SortSectionId = "sort"
internal let LayoutSectionId = "layout"
internal let GridOptionId = "grid"
internal let ListOptionId = "list"
