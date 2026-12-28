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
  private var lookup: ListsItemLookup
  public var itemsById: ModelStringMap<ReadableItem> { lookup.itemsById }
  public private(set) var shown: ListsFilter = .All
  public private(set) var page: ListsPlacePage?
  public private(set) var cells: [PlacedListsCell] = []
  public private(set) var rows: [ListsDrawingRow] = []
  public private(set) var presentations = ModelStringMap<ListPresentation>()
  public private(set) var searchResult = ListsSearchResult(lists: [], books: [])
  public private(set) var openFold: ListsFold?
  public private(set) var revision = 0
  public private(set) var scrollReset = 0
  public private(set) var columns = 1
  public private(set) var overlaps = true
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
  @ObservationIgnored private var previews = ListPreviews()
  @ObservationIgnored private var searchIndex: (catalog: ObjectIdentifier, index: ListsSearchIndex)?
  /// Where the folders stood when the results took their place.
  @ObservationIgnored private var foldersPlace: ListsGridState?
  @ObservationIgnored private var queryShown = ""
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
    let overlaps: Bool
  }
  private struct PresentationKey: Equatable {
    let catalog: ObjectIdentifier
    let lookup: ObjectIdentifier
    let hiddenPage: PageKey?
  }
  public convenience init(
    catalog: ListsCatalog, underWay: UserListUnderWay? = nil,
    itemsById: ModelStringMap<ReadableItem> = [:],
    choices: ListsChoices = ListsChoices(), route: ListsRouteState? = nil,
    saved: Snapshot? = nil,
    actions: ListsScreenActions
  ) throws {
    try self.init(catalog: catalog, underWay: underWay, lookup: ListsItemLookup(itemsById),
                  choices: choices, route: route, saved: saved, actions: actions)
  }
  package init(
    catalog: ListsCatalog, underWay: UserListUnderWay?, lookup: ListsItemLookup,
    choices: ListsChoices, route: ListsRouteState?, saved: Snapshot? = nil,
    actions: ListsScreenActions
  ) throws {
    self.catalog = catalog
    self.underWay = underWay
    self.lookup = lookup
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
    try update(catalog: catalog, underWay: underWay, lookup: ListsItemLookup(itemsById), choices: choices)
  }
  package func update(
    catalog: ListsCatalog, underWay: UserListUnderWay?, lookup: ListsItemLookup, choices: ListsChoices
  ) throws {
    if self.catalog !== catalog { self.catalog = catalog }
    self.underWay = underWay
    if self.lookup !== lookup { self.lookup = lookup }
    self.choices = choices
    try synchronize()
  }
  func resizeGrid(columns count: Int, overlaps: Bool = true) throws {
    guard count > 0, count != columns || self.overlaps != overlaps else { return }
    let saved = route.gridState
    let index = max(0, saved.firstVisibleItemIndex)
    let line = cells.dropFirst(index).prefix(columns)
    let wasFolderLine = line.first?.cell.inDrawer == true
    let target = line.lazy.compactMap { placed -> (String, String)? in
      guard case .Folder(let section, let list, _, _, _, _, _) = placed.cell else { return nil }
      return (section, list.id)
    }.first
    columns = count
    self.overlaps = overlaps
    try synchronize()
    var next = index
    if wasFolderLine, let (section, id) = target {
      next = cells.firstIndex {
        guard case .Folder(let place, let list, _, _, _, _, _) = $0.cell else { return false }
        return textEquals(list.id, id) && (shown == .All || textEquals(section, place))
      } ?? index
    }
    next = min(next, max(0, cells.count - 1))
    while next > 0 && !cells[next].cell.startsLine { next -= 1 }
    if next != index { reportScroll(index: next, offset: saved.firstVisibleItemScrollOffset) }
  }

  public func synchronize() throws {
    // All and Yours always exist. Server chips follow the catalog's server list.
    let next: ListsFilter = route.filter.sourceType.map { catalog.servers.contains($0) } == false
      ? .All : route.filter
    let pk = PageKey(catalog: ObjectIdentifier(catalog), shown: next, choices: choices)
    let query = trimmed(route.searchQuery)
    let ck = CellsKey(
      page: pk, underWay: underWay, query: textKey(query),
      fold: next == shown ? openFold : nil, columns: columns, overlaps: overlaps)
    let presentation = PresentationKey(
      catalog: pk.catalog, lookup: ObjectIdentifier(lookup),
      hiddenPage: ck.fold == .Hidden && query.isEmpty ? pk : nil)
    if ck == cellsKey {
      if presentation != presentationKey {
        if let updated = previews.replacingCovers(in: presentations, lookup: lookup, caption: tileCaption) {
          presentations = updated
        }
        presentationKey = presentation
      }
      return
    }
    if next != shown { openFold = nil }
    shown = next
    if let before = shownBefore, !textEquals(before, shown.key) {
      route.gridState = ListsGridState()
      if route.openListId == nil { route.scrolled = false }
      scrollReset += 1
    }
    shownBefore = shown.key
    keepPlace(query)
    if pk != pageKey {
      page =
        shown == .All
        ? nil : catalog.placePage(shown, choices.placeChoice(shown))
      pageKey = pk
    }
    if presentation != presentationKey {
      let hidden = presentation.hiddenPage == nil ? [] : page?.hidden ?? []
      presentations = previews.refresh(
        catalog: catalog, hidden: hidden, lookup: lookup, previous: presentations,
        caption: tileCaption)
      presentationKey = presentation
    }
    let found = find(query)
    var built = try buildListsCells(
      catalog: catalog, filter: shown, page: page, underWay: underWay,
      query: query, openFold: openFold, columns: columns, rowColumns: 1,
      found: found, line: { list, withPlace in
        guard let value = presentations[list.id] else {
          return list.folderLine(catalog.progressByItemId, withPlace: withPlace)
        }
        return withPlace ? value.folderPlaceLine : value.folderLine
      })
    // The places, the kinds and Sort stay above the rows (`ListsScreen.tools`).
    built.removeAll { switch $0.cell { case .Places, .Tools: true; default: false } }
    if !built.isEmpty { built[0].top = .zero }
    cells = built
    letterTargets = [:]
    if let page, let first = built.firstIndex(where: {
      if case .Folder("main", _, _, _, _, _, _) = $0.cell { true } else { false }
    }) {
      var index = first
      for group in page.groups {
        if let letter = group.letter { letterTargets[letter] = index }
        index += group.lists.count
      }
    }
    letterStrip = page?.letters.map { AppLetterStripDefaults.lettersFor(present: $0) } ?? []
    currentLetter = Array(letterTargets).last { $0.value <= route.gridState.firstVisibleItemIndex }?.key
    rows = try ListsDrawingRow.pack(
      built.map { placed in
        ListsCellPresentation(placed: placed, progress: catalog.progressByItemId,
          bookLine: { book in computeCaption(.book) { bookLine(book) } },
          computeCaption: computeCaption)
      }, columns: columns, overlaps: overlaps)
    searchResult = found
    cellsKey = ck
    revision += 1
  }

  /// Results start at the top. The folders come back where they were.
  private func keepPlace(_ query: String) {
    guard !textEquals(query, queryShown) else { return }
    if query.isEmpty {
      route.gridState = foldersPlace ?? ListsGridState()
      foldersPlace = nil
    } else {
      if queryShown.isEmpty { foldersPlace = route.gridState }
      route.gridState = ListsGridState()
    }
    queryShown = query
    scrollReset += 1
  }

  /// Every list, whichever place was open.
  private func find(_ query: String) -> ListsSearchResult {
    guard !query.isEmpty else {
      searchIndex = nil
      return ListsSearchResult(lists: [], books: [])
    }
    let id = ObjectIdentifier(catalog)
    if searchIndex?.catalog != id { searchIndex = (id, ListsSearchIndex(catalog.visibleOf(.All))) }
    return searchIndex?.index.find(query) ?? ListsSearchResult(lists: [], books: [])
  }

  private func tileCaption(_ list: UserList, _ read: Int) -> String {
    computeCaption(.tile) { list.tileCaption(read: read) }
  }

  private func bookLine(_ book: ListsFoundBook) -> String {
    let line = book.whereLine { list in
      previews.position(of: book.entry.itemId, in: list, tile: presentations[list.id])
    }
    return book.entry.isMissingIssue ? "Not in your library · " + line : line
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
  public func endSearch() throws {
    route.endSearch()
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
  private var filtering: Bool { !trimmed(route.searchQuery).isEmpty }
  /// The rows to pick from: during a search what it found, wherever it is, otherwise the open place's lists.
  public var pickable: [UserList] {
    if filtering { return searchResult.lists }
    return catalog.listsOf(shown).filter { route.selection?.contains($0.id) == true || !catalog.isLeftOut($0) }
  }
  public func selectAll() {
    if filtering { return select(ModelStringSet(searchResult.lists.map(\.id))) }
    if ownsRoute { route.updateSelectableIds(from: catalog) }
    select(ModelStringSet(route.selectableIds))
  }
  /// The keyboard's Search key opens the first result, a list before a book.
  public func submit() {
    guard filtering, route.selection == nil, (try? synchronize()) != nil else { return }
    if let list = searchResult.lists.first {
      actions.onOpenList(list)
    } else if let book = searchResult.books.first {
      open(book)
    }
  }
  /// A found book opens its page. An issue that isn't in the library has none: the list that names it opens.
  public func open(_ book: ListsFoundBook) {
    if book.entry.isMissingIssue {
      if let list = book.lists.first { actions.onOpenList(list) }
    } else {
      actions.onOpenBook(itemsById[book.entry.itemId] ?? book.entry.asReadableItem())
    }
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
  func updateLetter(front: Int) {
    guard !letterTargets.isEmpty else { return }
    let letter = Array(letterTargets).last { $0.value <= front }?.key
    if currentLetter != letter { currentLetter = letter }
  }

  public func reportScroll(index: Int, offset: Int, front: Int? = nil) {
    route.gridState = ListsGridState(
      firstVisibleItemIndex: index, firstVisibleItemScrollOffset: max(0, offset))
    let scrolled = index > 0 || offset > 0
    if route.openListId == nil, route.scrolled != scrolled { route.scrolled = scrolled }
    updateLetter(front: front ?? index)
  }
}

public func listMenuActions(
  list: UserList, preference: ListPreference,
  onPin: @escaping (Bool) -> Void, onHide: @escaping (Bool) -> Void,
  onSelect: (() -> Void)?, onEdit: @escaping () -> Void
) -> [AppContextAction] {
  let place = list.server?.sourceType.displayName()
  let reason =
    list.kind.worksItselfOut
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
