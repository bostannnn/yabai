import CoreModel
import FeatureLibrary
import Observation
import YabaiUI

@MainActor @Observable public final class UserListPageState {
  public private(set) var list: UserList
  public private(set) var books: [UserListBook]
  public private(set) var next: UserListBook?
  public private(set) var coverItems: [ReadableItem] = []
  public private(set) var caption = ""
  public private(set) var summary = ""
  public private(set) var pills: [String] = []
  public private(set) var shown: [Book] = []
  public private(set) var emptyTitle = ""
  public private(set) var emptyLine = ""
  public private(set) var headingCount = ""
  public private(set) var filtersCount = 0
  public private(set) var showsFilters = false
  public private(set) var filterPanels: [LibraryFilterPanel] = []
  public private(set) var listItems: [ReadableItem] = []
  public private(set) var narrowing = LibraryFilterState()
  public private(set) var onDeviceItemIds: ModelStringSet
  public private(set) var revision = 0
  @ObservationIgnored private var booksKey: [UserListBook]?
  @ObservationIgnored private var shownKey: ShownKey?
  private struct ShownKey: Equatable {
    let books: [UserListBook]
    let kind: UserListKind
    let numbered: Bool
    let hideFinished: Bool
    let narrowing: LibraryFilterState
    let onDevice: ModelStringSet
  }
  public var selection: ModelStringSet?
  public var renameOpen = false
  public var deleteOpen = false
  public var renameName: String
  public var renameDescription: String
  public let canSelect: Bool
  public var onSelectionChange: (ModelStringSet?) -> Void
  public var onOpenBook: (UserListBook) -> Void
  public var onEdit: () -> Void
  public var onAddBooks: (() -> Void)?
  /// The app installs the library Filters panel over these books; it returns its picks here.
  public var onFilters: (UserListPageState) -> Void
  public struct Book: Identifiable {
    public let id: [UInt16]
    public let book: UserListBook
    public let number: Int?
    public let isNext: Bool
    public let isSeries: Bool
    public let title: String, line: String
  }
  public init(
    list: UserList, books: [UserListBook], onDeviceItemIds: ModelStringSet = [],
    canSelect: Bool = false,
    onOpenBook: @escaping (UserListBook) -> Void, onEdit: @escaping () -> Void,
    onAddBooks: (() -> Void)? = nil, onFilters: @escaping (UserListPageState) -> Void,
    onSelectionChange: @escaping (ModelStringSet?) -> Void = { _ in }
  ) throws {
    self.list = list
    self.books = books
    self.onDeviceItemIds = onDeviceItemIds
    self.canSelect = canSelect
    self.onOpenBook = onOpenBook
    self.onEdit = onEdit
    self.onAddBooks = onAddBooks
    self.onFilters = onFilters
    self.onSelectionChange = onSelectionChange
    renameName = list.name
    renameDescription = list.description ?? ""
    try rebuild()
  }
  public func update(list: UserList, books: [UserListBook], onDeviceItemIds: ModelStringSet = [])
    throws
  {
    guard self.list != list || self.books != books || self.onDeviceItemIds != onDeviceItemIds else {
      return
    }
    if !textEquals(self.list.id, list.id) {
      narrowing = LibraryFilterState()
      selection = nil
      renameName = list.name
      renameDescription = list.description ?? ""
    }
    self.list = list
    self.books = books
    self.onDeviceItemIds = onDeviceItemIds
    try rebuild()
  }
  public func setNarrowing(_ value: LibraryFilterState) throws {
    guard narrowing != value else { return }
    narrowing = value
    try rebuild()
  }
  public func select(_ selection: ModelStringSet?) {
    self.selection = selection
    onSelectionChange(selection)
  }
  public func selectAll() { select(ModelStringSet(list.entries.map(\.itemId))) }
  public func tap(_ book: UserListBook) {
    if var selected = selection {
      if selected.contains(book.entry.itemId) {
        selected.remove(book.entry.itemId)
      } else {
        selected.insert(book.entry.itemId)
      }
      select(selected)
    } else if !book.isMissing {
      onOpenBook(book)
    }
  }
  public func openFilters() {
    if list.smart?.filter != nil && list.server == nil && list.isEditable {
      onEdit()
    } else {
      onFilters(self)
    }
  }
  public func startRename() {
    renameName = list.name
    renameDescription = list.description ?? ""
    renameOpen = true
  }
  public func rename(_ onSave: (String, String) -> Void) {
    guard !trimmed(renameName).isEmpty else { return }
    renameOpen = false
    onSave(trimmed(renameName), trimmed(renameDescription))
  }
  public func menu(
    preference: ListPreference, onPin: @escaping (Bool) -> Void, onHide: @escaping (Bool) -> Void
  ) -> [AppContextAction] {
    var result: [AppContextAction] = []
    if list.isEditable && list.smart != nil {
      result.append(
        .init(
          id: "filters", title: "Change filters",
          supporting: list.smart?.filter != nil && list.server == nil
            ? "Opens Filters with this list's picks" : "Its rules", icon: .Tune, action: onEdit))
    }
    if onAddBooks != nil {
      result.append(
        .init(id: "add", title: "Add books", supporting: "Pick them in the library", icon: .Add) {
          self.onAddBooks?()
        })
      result.append(
        .init(
          id: "select", title: "Select books", supporting: "To remove them or move them up",
          icon: .Checklist
        ) { self.select([]) })
    }
    if list.isEditable && list.kind != .WantToRead {
      result.append(.init(id: "rename", title: "Rename", icon: .Edit, action: startRename))
    }
    result.append(
      .init(
        id: "pin", title: preference.isPinned ? "Unpin" : "Pin to the top",
        icon: preference.isPinned ? .KeepOff : .Keep
      ) { onPin(!preference.isPinned) })
    result.append(
      .init(
        id: "hide", title: preference.hidden ? "Show again" : "Hide from Lists",
        icon: .VisibilityOff
      ) { onHide(!preference.hidden) })
    if list.isEditable && (list.kind == .User || list.kind == .Smart || list.server != nil) {
      result.append(
        .init(
          id: "delete", title: "Delete list", supporting: "Its books stay in your library",
          icon: .Delete, destructive: true
        ) { self.deleteOpen = true })
    }
    return result
  }
  public func bookMenu(
    _ book: UserListBook, context: LibraryItemActionContext?,
    onDeleteImported: ((ReadableItem) -> Void)?
  ) -> [AppContextAction] {
    guard selection == nil else { return [] }
    guard let item = book.item, let context else {
      return canSelect
        ? [
          AppContextAction(id: "select", title: "Select", icon: .Checklist) {
            self.select(ModelStringSet([book.entry.itemId]))
          }
        ] : []
    }
    return libraryItemMenuEntries(
      item: item, context: context, canSelect: canSelect, canDeleteImported: onDeleteImported != nil
    ).enumerated().map { index, entry in
      AppContextAction(
        id: String(index), title: entry.title, enabled: entry.enabled,
        destructive: entry.action == .deleteImported || entry.action == .deleteDownload,
        dividerBefore: entry.dividerBefore
      ) {
        performLibraryItemMenuAction(
          entry.action, item: item, context: context, onDeleteImported: { onDeleteImported?($0) },
          onSelect: { _ in self.select(ModelStringSet([book.entry.itemId])) })
      }
    }
  }
  private func rebuild() throws {
    if booksKey != books {
      next = books.nextToRead()
      coverItems = books.prefix(4).map { $0.item ?? $0.entry.asReadableItem() }
      filterPanels = listFilterPanels(books)
      listItems = books.compactMap(\.item)
      booksKey = books
    }
    caption = list.headerCaption(books)
    summary = list.kind == .ServerCollection ? books.seriesSummaryLine() : books.summaryLine()
    pills = list.smart?.rules.pills() ?? []
    if let picks = list.smart?.filter, list.server == nil && list.isEditable {
      showsFilters = true
      filtersCount = libraryAppliedFilterCount(
        state: picks.filters, panels: availableLibraryFilterPanels(picks.sourceType))
    } else {
      showsFilters = list.kind != .ServerCollection && !listItems.isEmpty
      filtersCount = libraryAppliedFilterCount(state: narrowing, panels: filterPanels)
    }
    let key = ShownKey(
      books: books, kind: list.kind, numbered: list.isReadingOrder, hideFinished: list.hideFinished,
      narrowing: narrowing, onDevice: onDeviceItemIds)
    guard key != shownKey else { return }
    shownKey = key
    let progress = ModelStringMap(books.map { ($0.item?.id ?? $0.entry.itemId, $0.progress) })
    let narrowed: ModelStringSet? =
      narrowing.isEmpty
      ? nil
      : ModelStringSet(
        applyLibraryFilters(
          items: listItems, filters: narrowing,
          downloadedRemoteItemIds: onDeviceItemIds,
          readingStatusProvider: { readingStatus(progress[$0.id] ?? nil) }
        ).map(\.id))
    let mixesSources = Set(books.map { $0.entry.sourceType }).count > 1
    var seen = ModelStringMap<Int>()
    shown = try books.enumerated().compactMap { position, book in
      guard !list.hideFinished || !book.isFinished,
        narrowed == nil || book.item.map({ narrowed?.contains($0.id) == true }) == true
      else { return nil }
      let count = (seen[book.entry.itemId] ?? 0) + 1
      seen[book.entry.itemId] = count
      let isNext = book == next && list.isReadingOrder
      let isSeries = book.item.map { $0.sourceType == .KAVITA && $0.isSeriesContainer() } == true
      let line =
        try isSeries
        ? book.seriesRowLine() : book.rowLine(showSource: mixesSources)
      return Book(
        id: textKey("book:\(book.entry.itemId)" + (count > 1 ? ":\(count)" : "")), book: book,
        number: list.isReadingOrder ? position + 1 : nil, isNext: isNext, isSeries: isSeries,
        title: book.item?.libraryBookTitle() ?? book.entry.title,
        line: (isNext ? "Next · " : "") + line)
    }
    headingCount = narrowed != nil ? "\(shown.count) of \(books.count)" : String(shown.count)
    emptyTitle =
      narrowed != nil
      ? "No book here fits these filters"
      : !books.isEmpty ? "Every book here is finished" : "No books yet"
    if narrowed != nil {
      emptyLine = "Filters only narrow what shows here; the list keeps its books."
    } else if !books.isEmpty {
      emptyLine = "Hide finished is on."
    } else {
      switch list.kind {
      case .Stalled:
        emptyLine =
          "Nothing has stalled: every book you started was opened in the last three weeks."
      case .Smart: emptyLine = "Nothing in your library matches these filters now."
      case .ServerMagicShelf:
        emptyLine =
          "Nothing on \(list.server?.sourceType.displayName() ?? "null") matches these rules now."
      case .ServerCollection: emptyLine = "Nothing in this collection that your library holds."
      default:
        emptyLine =
          onAddBooks != nil
          ? "Pick them in the library: they come straight here. Or long-press covers anywhere in the library and choose Add to list."
          : "Nothing here yet, or nothing your library holds."
      }
    }
    revision += 1
  }
}
