import CoreModel
import FeatureLibrary
import Observation
import SwiftUI
import YabaiUI

/// The Compose remember keys are retained independently from selection and cover rendering.
@MainActor @Observable public final class ListsScreenState {
  public let route: ListsRouteState
  private let ownsRoute: Bool
  public private(set) var catalog: ListsCatalog
  public private(set) var choices: ListsChoices
  public private(set) var underWay: UserListUnderWay?
  public private(set) var itemsById: ModelStringMap<ReadableItem>
  public private(set) var shown: ListsFilter = .All
  public private(set) var page: ListsPlacePage?
  public private(set) var cells: [PlacedListsCell] = []
  public private(set) var rows: [ListsDrawingRow] = []
  public private(set) var presentations = ModelStringMap<ListPresentation>()
  public private(set) var searchResult = ListsSearchResult(lists: [], books: [])
  public private(set) var openFold: ListsFold?
  public private(set) var revision = 0
  public private(set) var scrollReset = 0
  public private(set) var columns = 3
  public private(set) var letterTargets = ModelStringMap<Int>()
  public private(set) var letterStrip: [String] = []
  public private(set) var currentLetter: String?
  enum CaptionComputation: Hashable { case tile, row, book }
  @ObservationIgnored var onCaptionComputation: (CaptionComputation) -> Void = { _ in }
  func computeCaption(_ kind: CaptionComputation, _ compute: () -> String) -> String {
    onCaptionComputation(kind)
    return compute()
  }
  public var actions: ListsScreenActions
  @ObservationIgnored private var cellsKey: CellsKey?
  @ObservationIgnored private var pageKey: PageKey?
  @ObservationIgnored private var presentationKey: PresentationKey?
  public struct Snapshot: Codable, Sendable {
    public var route: ListsRouteState.Snapshot
    public var shownBefore: String
    public var firstVisibleItemIndex: Int
    public var firstVisibleItemScrollOffset: Int
  }
  @ObservationIgnored private var shownBefore: String?
  private struct PageKey: Equatable {
    let catalog: ObjectIdentifier
    let shown: ListsFilter
    let choices: ListsChoices
  }
  private struct CellsKey: Equatable {
    let page: PageKey
    let underWay: UserListUnderWay?
    let query: [UInt16]
    let fold: ListsFold?
    let columns: Int
  }
  private struct PresentationKey: Equatable {
    let catalog: ObjectIdentifier
    let items: ModelStringMap<ReadableItem>
  }
  public init(
    catalog: ListsCatalog, underWay: UserListUnderWay? = nil,
    itemsById: ModelStringMap<ReadableItem> = [:],
    choices: ListsChoices = ListsChoices(), route: ListsRouteState? = nil,
    saved: Snapshot? = nil,
    actions: ListsScreenActions
  ) throws {
    self.catalog = catalog
    self.underWay = underWay
    self.itemsById = itemsById
    self.choices = choices
    ownsRoute = saved != nil || route == nil
    self.route = saved.map { ListsRouteState.restore($0.route) } ?? route ?? ListsRouteState()
    if let saved {
      self.route.gridState = ListsGridState(
        firstVisibleItemIndex: saved.firstVisibleItemIndex,
        firstVisibleItemScrollOffset: saved.firstVisibleItemScrollOffset)
    }
    shownBefore = saved?.shownBefore
    self.actions = actions
    try synchronize()
  }
  public func save() -> Snapshot {
    Snapshot(
      route: route.save(), shownBefore: shownBefore ?? shown.key,
      firstVisibleItemIndex: route.gridState.firstVisibleItemIndex,
      firstVisibleItemScrollOffset: route.gridState.firstVisibleItemScrollOffset)
  }
  public func update(
    catalog: ListsCatalog, underWay: UserListUnderWay?, itemsById: ModelStringMap<ReadableItem>,
    choices: ListsChoices
  ) throws {
    self.catalog = catalog
    self.underWay = underWay
    self.itemsById = itemsById
    self.choices = choices
    try synchronize()
  }
  public func synchronize() throws {
    let next = catalog.places.contains { $0.first == route.filter } ? route.filter : .All
    if next != shown { openFold = nil }
    shown = next
    if let before = shownBefore, !textEquals(before, shown.key) {
      route.gridState = ListsGridState()
      route.scrolled = false
      scrollReset += 1
    }
    shownBefore = shown.key
    let pk = PageKey(catalog: ObjectIdentifier(catalog), shown: shown, choices: choices)
    if pk != pageKey {
      page =
        shown == .All
        ? nil : catalog.placePage(shown, choices.placeChoice(shown))
      pageKey = pk
    }
    let query = trimmed(route.searchQuery)
    let ck = CellsKey(
      page: pk, underWay: underWay, query: textKey(query), fold: openFold, columns: columns)
    if ck != cellsKey {
      var built = try buildListsCells(
        catalog: catalog, filter: shown, page: page, underWay: underWay,
        query: query, openFold: openFold, columns: columns, rowColumns: 1)
      if query.isEmpty, let page {
        built = listsCoverGroupCells(built, page: page)
      }
      // The decided iPhone order puts the reading card before the place chips.
      if let card = built.firstIndex(where: { if case .Card = $0.cell { true } else { false } }) {
        var first = built.remove(at: card)
        first.top = .zero
        if !built.isEmpty { built[0].top = AppLayout.sectionGap }
        built.insert(first, at: 0)
      }
      cells = built
      letterTargets = ModelStringMap(built.enumerated().compactMap { index, placed in
        if case .Letter(let letter) = placed.cell { return (letter, index) }
        return nil
      })
      letterStrip = page?.letters.map { AppLetterStripDefaults.lettersFor(present: $0) } ?? []
      currentLetter = Array(letterTargets).last { $0.value <= route.gridState.firstVisibleItemIndex }?.key
      rows = try ListsDrawingRow.pack(
        built.map { placed in
          ListsCellPresentation(placed: placed, progress: catalog.progressByItemId,
            computeCaption: computeCaption)
        }, columns: columns)
      searchResult = catalog.search(query, shown)
      cellsKey = ck
      revision += 1
    }
    let presentationKey = PresentationKey(catalog: ObjectIdentifier(catalog), items: itemsById)
    if self.presentationKey != presentationKey {
      presentations = ModelStringMap(
        catalog.listsOf(.All).map { list in
          (
            list.id,
            ListPresentation(
              list: list,
              coverItems: Array(list.sortedEntries().prefix(4)).map {
                itemsById[$0.itemId] ?? $0.asReadableItem()
              },
              fraction: list.readFraction(catalog.progressByItemId),
              tileCaption: computeCaption(.tile) { list.tileCaption(catalog.progressByItemId) })
          )
        })
      self.presentationKey = presentationKey
    }
  }
  public func setFilter(_ filter: ListsFilter) throws {
    route.filter = filter
    try synchronize()
    actions.onFilterChange(filter)
  }
  public func setChoice(_ choice: ListsPlaceChoice) throws {
    choices.places[shown.key] = choice
    try synchronize()
    actions.onPlaceChoiceChange(shown, choice)
  }
  public func setQuery(_ query: String) throws {
    route.searchQuery = query
    try synchronize()
  }
  public func toggleFold(_ fold: ListsFold) throws {
    openFold = openFold == fold ? nil : fold
    try synchronize()
  }
  public func back() throws -> Bool {
    let result = route.back()
    try synchronize()
    return result
  }
  public func select(_ ids: ModelStringSet?) {
    guard ids == nil || route.openListId == nil else { return }
    route.selection = ids
    actions.onSelectionChange(ids)
  }
  public func selectAll() {
    if ownsRoute { route.updateSelectableIds(from: catalog) }
    select(ModelStringSet(route.selectableIds))
  }
  public func tap(_ list: UserList) {
    guard var selection = route.selection else {
      actions.onOpenList(list)
      return
    }
    if selection.contains(list.id) { selection.remove(list.id) } else { selection.insert(list.id) }
    select(selection)
  }
  public func pinSelection() {
    actions.onPin(selectedLists, true)
    select(nil)
  }
  public func hideSelection() {
    actions.onHide(selectedLists, true)
    select(nil)
  }
  public var selectedLists: [UserList] {
    catalog.listsOf(.All).filter { route.selection?.contains($0.id) == true }
  }
  public func menu(_ list: UserList) -> [AppContextAction] {
    guard route.selection == nil else { return [] }
    let preference = catalog.preference(list)
    return listMenuActions(
      list: list, preference: preference,
      onPin: { self.actions.onPin([list], $0) }, onHide: { self.actions.onHide([list], $0) },
      onSelect: route.openListId == nil ? { self.select(ModelStringSet([list.id])) } : nil,
      onEdit: { self.actions.onEdit(list) })
  }
  public func reportScroll(index: Int, offset: Int) {
    route.gridState = ListsGridState(
      firstVisibleItemIndex: index, firstVisibleItemScrollOffset: max(0, offset))
    route.scrolled = index > 0 || offset > 0
    currentLetter = Array(letterTargets).last { $0.value <= index }?.key
  }
}

public struct ListPresentation: Hashable, Sendable {
  public let list: UserList
  public let coverItems: [ReadableItem]
  public let fraction: Float?
  public let tileCaption: String
}
public struct ListsDrawingRow: Identifiable {
  public let id: [UInt16]
  public let firstCellIndex: Int
  public let cells: [ListsCellPresentation]
  static func pack(_ cells: [ListsCellPresentation], columns: Int) throws -> [Self] {
    var result: [Self] = []
    var index = 0
    while index < cells.count {
      let first = index
      var line = [cells[index]]
      index += 1
      if case .Tile = line[0].cell {
        while index < cells.count && line.count < columns {
          guard case .Tile(let section, _, _) = cells[index].cell,
            case .Tile(let previous, _, _) = line[0].cell, textEquals(section, previous)
          else { break }
          line.append(cells[index])
          index += 1
        }
      }
      result.append(Self(id: textKey(try line[0].cell.key), firstCellIndex: first, cells: line))
    }
    return result
  }
}

public func listMenuActions(
  list: UserList, preference: ListPreference,
  onPin: @escaping (Bool) -> Void, onHide: @escaping (Bool) -> Void,
  onSelect: (() -> Void)?, onEdit: @escaping () -> Void
) -> [AppContextAction] {
  let place = list.server?.sourceType.displayName()
  let reason =
    list.kind == .Stalled
    ? "Works itself out from your reading" : !list.isEditable ? "Someone else's: read-only" : nil
  var actions = [
    AppContextAction(
      id: "pin", title: preference.isPinned ? "Unpin" : "Pin to the top",
      supporting: preference.isPinned ? nil : "First on All and on \(place ?? "Your lists")",
      icon: preference.isPinned ? .KeepOff : .Keep, action: { onPin(!preference.isPinned) }),
    AppContextAction(
      id: "hide", title: preference.hidden ? "Show again" : "Hide from Lists",
      supporting: preference.hidden
        ? nil : "Stays on \(place ?? "this device"). Hidden brings it back.",
      icon: .VisibilityOff, action: { onHide(!preference.hidden) }),
  ]
  if let onSelect {
    actions.append(.init(id: "select", title: "Select several", icon: .SelectAll, action: onSelect))
  }
  actions.append(.init(
    id: "edit", title: "Edit", supporting: reason, icon: .Edit, enabled: reason == nil,
    action: onEdit))
  return actions
}
