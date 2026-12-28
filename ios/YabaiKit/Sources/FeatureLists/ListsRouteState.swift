import CoreModel
import Observation

@MainActor @Observable public final class ListsRouteState {
  public var openListId: String?
  public var searchQuery: String
  /// The field is in use. The folders stay until something is typed.
  public var searchOpen = false
  public var searching: Bool { searchOpen || !trimmed(searchQuery).isEmpty }
  public var filter: ListsFilter
  public var editDraft: UserListDraft? {
    didSet { if oldValue != editDraft { pendingSave = nil } }
  }
  public var smartDraft: SmartListDraft? {
    didSet { if oldValue != smartDraft { pendingSave = nil } }
  }

  /// Dismissing or replacing a draft invalidates its outstanding reply.
  public final class SaveRequest: Sendable {}
  private var pendingSave: SaveRequest?
  public var saving: Bool { pendingSave != nil }

  public func beginSave() -> SaveRequest? {
    guard isEditing || isNewListOpen, !saving else { return nil }
    let request = SaveRequest()
    pendingSave = request
    return request
  }

  public func finishSave(_ request: SaveRequest, succeeded: Bool, createdId: String? = nil) {
    guard pendingSave === request else { return }
    pendingSave = nil
    guard succeeded else { return }
    if let createdId {
      isNewListOpen = false
      openList(createdId)
    } else {
      editDraft = nil
      smartDraft = nil
    }
  }

  public var scrolled = false
  public var isNewListOpen = false {
    didSet { if oldValue && !isNewListOpen { pendingSave = nil } }
  }
  public var isImportRequested = false
  public var selection: ModelStringSet?
  public private(set) var selectableIds: [String] = []

  /// A disconnected place can still be the stored filter while the chips show All.
  public func updateSelectableIds(from catalog: ListsCatalog) {
    let ids = catalog.visibleOf(filter).map(\.id)
    if !ids.elementsEqual(selectableIds, by: textEquals) { selectableIds = ids }
  }
  public var isWhatListsShowsOpen = false
  public var isSmartSourcePickOpen = false
  public var isRenameOpen = false
  public var isDeleteOpen = false
  public var isAddBooksRequested = false
  public var isChangeFiltersRequested = false
  public var bookSelection: ModelStringSet?
  public var openListSnapshot: UserList?
  public var libraryMode: ListLibraryMode?
  /// Scroll position retained across opening a list; screen slice binds its grid to these values.
  public var gridState = ListsGridState()
  public init(openListId: String? = nil, searchQuery: String = "", filter: ListsFilter = .All) {
    self.openListId = openListId
    self.searchQuery = searchQuery
    self.filter = filter
  }
  public var isEditing: Bool { editDraft != nil || smartDraft != nil }
  public func openList(_ listId: String) {
    if openListId.map(textKey) != textKey(listId) { scrolled = false }
    openListId = listId
    editDraft = nil
    smartDraft = nil
    selection = nil
    bookSelection = nil
  }
  /// A vanished list has no page to return to after dismissing its editor or selection.
  package func closeMissingList(_ id: [UInt16]) {
    guard openListId.map(textKey) == id, openListSnapshot == nil else { return }
    bookSelection = nil
    if editDraft.map({ textKey($0.listId) }) == id { editDraft = nil }
    if smartDraft?.listId.map(textKey) == id { smartDraft = nil }
    isRenameOpen = false
    isDeleteOpen = false
    isAddBooksRequested = false
    isChangeFiltersRequested = false
    openListId = nil
    scrolled = false
  }

  public var canGoBack: Bool {
    selection != nil || bookSelection != nil || isEditing || openListId != nil || searching || filter != .All
  }
  @discardableResult public func back() -> Bool {
    if selection != nil {
      selection = nil
    } else if bookSelection != nil {
      bookSelection = nil
    } else if smartDraft != nil {
      smartDraft = nil
    } else if editDraft != nil {
      editDraft = nil
    } else if openListId != nil {
      openListId = nil
      scrolled = false
    } else if searching {
      endSearch()
    } else if filter != .All {
      filter = .All
    } else {
      return false
    }
    return true
  }
  public func endSearch() {
    if searchOpen { searchOpen = false }
    if !searchQuery.isEmpty { searchQuery = "" }
  }
  public struct Snapshot: Codable, Hashable, Sendable {
    public var openListId: String?
    public var searchQuery: String?
    public var filterKey: String?
    public init(openListId: String?, searchQuery: String?, filterKey: String?) {
      self.openListId = openListId
      self.searchQuery = searchQuery
      self.filterKey = filterKey
    }
    public static func == (lhs: Self, rhs: Self) -> Bool {
      lhs.openListId.map(textKey) == rhs.openListId.map(textKey)
        && lhs.searchQuery.map(textKey) == rhs.searchQuery.map(textKey)
        && lhs.filterKey.map(textKey) == rhs.filterKey.map(textKey)
    }
    public func hash(into hasher: inout Hasher) {
      hasher.combine(openListId.map(textKey))
      hasher.combine(searchQuery.map(textKey))
      hasher.combine(filterKey.map(textKey))
    }

  }
  public func save() -> Snapshot {
    Snapshot(openListId: openListId, searchQuery: searchQuery, filterKey: filter.key)
  }
  public static func restore(_ saved: Snapshot) -> ListsRouteState {
    ListsRouteState(
      openListId: saved.openListId, searchQuery: saved.searchQuery ?? "",
      filter: .fromKey(saved.filterKey))
  }
}
public struct ListsGridState: Hashable, Sendable {
  public var firstVisibleItemIndex: Int
  public var firstVisibleItemScrollOffset: Int
  public init(firstVisibleItemIndex: Int = 0, firstVisibleItemScrollOffset: Int = 0) {
    self.firstVisibleItemIndex = firstVisibleItemIndex
    self.firstVisibleItemScrollOffset = firstVisibleItemScrollOffset
  }
}
public enum ListLibraryMode: Hashable, Sendable {
  case NewSmart(sourceType: SourceType, previousFilters: LibraryFilterState)
  case ChangeFilters(
    listId: String, listName: String, sourceType: SourceType, previousFilters: LibraryFilterState)
  case AddBooks(
    listId: String, listName: String, sourceType: SourceType, inList: ModelStringSet = [],
    everySource: Bool = false)
  public func accepts(_ source: SourceType) -> Bool {
    if case .AddBooks(_, _, _, _, true) = self { return true }
    return sourceType == source
  }
  public var sourceType: SourceType {
    switch self {
    case .NewSmart(let s, _), .ChangeFilters(_, _, let s, _), .AddBooks(_, _, let s, _, _): s
    }
  }
}

extension ListLibraryMode {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.NewSmart(let a, let b), .NewSmart(let c, let d)): return a == c && b == d
    case (.ChangeFilters(let a, let b, let c, let d), .ChangeFilters(let e, let f, let g, let h)):
      return textEquals(a, e) && textEquals(b, f) && c == g && d == h
    case (.AddBooks(let a, let b, let c, let d, let x), .AddBooks(let e, let f, let g, let h, let y)):
      return x == y && textEquals(a, e) && textEquals(b, f) && c == g && d == h
    default: return false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .NewSmart(let s, let f):
      hasher.combine(0)
      hasher.combine(s)
      hasher.combine(f)
    case .ChangeFilters(let id, let name, let s, let f):
      hasher.combine(1)
      hasher.combine(textKey(id))
      hasher.combine(textKey(name))
      hasher.combine(s)
      hasher.combine(f)
    case .AddBooks(let id, let name, let s, let items, let everySource):
      hasher.combine(everySource)
      hasher.combine(2)
      hasher.combine(textKey(id))
      hasher.combine(textKey(name))
      hasher.combine(s)
      hasher.combine(items)
    }
  }
}
