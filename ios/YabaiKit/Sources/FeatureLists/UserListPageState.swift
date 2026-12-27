import CoreModel
import FeatureLibrary
import Observation
import YabaiUI

@MainActor @Observable public final class UserListPageState {
  private(set) var pane = ListPaneState()
  public private(set) var list: UserList
  public private(set) var books: [UserListBook]
  public private(set) var next: UserListBook?
  @ObservationIgnored weak var flight: ListFlight?
  public private(set) var coverItems: [ReadableItem] = []
  public private(set) var caption = ""
  public private(set) var summary = ""
  private(set) var facts = UserListFacts()
  public private(set) var pills: [String] = []
  public private(set) var shown: [Book] = []
  var firstBooksAction: (() -> Void)? { books.isEmpty ? onAddBooks : nil }
  var headerSummary: String? {
    if firstBooksAction != nil { return "No books yet. Pick titles from your library." }
    return books.isEmpty ? nil : summary
  }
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
  private var ratings: ModelStringMap<LibraryRatingBadgeState>
  @ObservationIgnored private var booksKey: [UserListBook]?
  @ObservationIgnored private var shownKey: ShownKey?
  private struct ShownKey: Equatable {
    let books: [UserListBook]
    let kind: UserListKind
    let ratings: ModelStringMap<LibraryRatingBadgeState>
    let numbered: Bool
    let hideFinished: Bool
    let canAddBooks: Bool
    let narrowing: LibraryFilterState
    let onDevice: ModelStringSet
  }
  public private(set) var selection: ModelStringSet?
  private var selectableIds = ModelStringSet()
  public var canSelectAll: Bool {
    guard let selection else { return false }
    return selectableIds.contains { !selection.contains($0) }
  }
  @ObservationIgnored package var selectionIsCurrent: () -> Bool = { true }
  public var renameOpen = false
  public var deleteOpen = false
  private var pendingRemoval: (item: ReadableItem, delete: (ReadableItem) -> Void)?
  package var deleteImportedItem: ReadableItem? { pendingRemoval?.item }

  package func dismissImportedRemoval() { pendingRemoval = nil }

  package func confirmImportedRemoval(_ item: ReadableItem) {
    guard let pendingRemoval, textEquals(pendingRemoval.item.id, item.id) else { return }
    self.pendingRemoval = nil
    pendingRemoval.delete(pendingRemoval.item)
  }

  public var renameName: String
  public var renameDescription: String
  private let selectionEnabled: Bool
  private let allowsBookChanges: (UserList) -> Bool
  public var canSelect: Bool { selectionEnabled && allowsBookChanges(list) && !shown.isEmpty }
  public var onSelectionChange: (ModelStringSet?) -> Void
  public var onOpenBook: (UserListBook) -> Void
  public var onEdit: () -> Void
  private var addBooks: (() -> Void)?
  public var onAddBooks: (() -> Void)? {
    get { allowsBookChanges(list) ? addBooks : nil }
    set { addBooks = newValue }
  }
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
    ratingByItemId: ModelStringMap<LibraryRatingBadgeState> = [:],
    canSelect: Bool = false, allowsBookChanges: @escaping (UserList) -> Bool = { _ in true },
    onOpenBook: @escaping (UserListBook) -> Void, onEdit: @escaping () -> Void,
    onAddBooks: (() -> Void)? = nil, onFilters: @escaping (UserListPageState) -> Void,
    onSelectionChange: @escaping (ModelStringSet?) -> Void = { _ in }
  ) throws {
    self.list = list
    self.books = books
    ratings = ratingByItemId
    self.onDeviceItemIds = onDeviceItemIds
    selectionEnabled = canSelect
    self.allowsBookChanges = allowsBookChanges
    self.onOpenBook = onOpenBook
    self.onEdit = onEdit
    addBooks = onAddBooks
    self.onFilters = onFilters
    self.onSelectionChange = onSelectionChange
    renameName = list.name
    renameDescription = list.description ?? ""
    try rebuild()
  }
  public func update(list: UserList, books: [UserListBook], onDeviceItemIds: ModelStringSet = [],
                     ratingByItemId: ModelStringMap<LibraryRatingBadgeState> = [:])
    throws
  {
    guard ratings != ratingByItemId || self.list != list || self.books != books || self.onDeviceItemIds != onDeviceItemIds else {
      return
    }
    if !textEquals(self.list.id, list.id) {
      pane = ListPaneState()
      dismissImportedRemoval()
      narrowing = LibraryFilterState()
      selection = nil
      renameName = list.name
      renameDescription = list.description ?? ""
    }
    self.list = list
    self.books = books
    ratings = ratingByItemId
    self.onDeviceItemIds = onDeviceItemIds
    try rebuild()
  }
  public func setNarrowing(_ value: LibraryFilterState) throws {
    guard narrowing != value else { return }
    narrowing = value
    try rebuild()
  }
  public func select(_ selection: ModelStringSet?) {
    guard selectionIsCurrent(), selection == nil || canSelect else { return }
    let visible = selection.map { ModelStringSet($0.filter(selectableIds.contains)) }
    self.selection = visible
    onSelectionChange(visible)
  }
  public func selectAll() { select(selectableIds) }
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
    preference: ListPreference, keepDownloadedLine: String? = nil,
    onSetKeepDownloaded: ((Bool) -> Void)? = nil, onPin: @escaping (Bool) -> Void, onHide: @escaping (Bool) -> Void
  ) -> [AppContextAction] {
    listPageMenu(list: list, preference: preference, onEdit: onEdit, onAddBooks: onAddBooks,
                 canSelect: canSelect, onSelect: { self.select([]) }, onRename: startRename,
                 onEditOrder: onEdit, keepDownloadedLine: keepDownloadedLine,
                 onSetKeepDownloaded: onSetKeepDownloaded, onPin: onPin, onHide: onHide,
                 onDelete: { self.deleteOpen = true })
  }
  public func bookMenu(
    _ book: UserListBook, context: LibraryItemActionContext?,
    onDeleteImported: ((ReadableItem) -> Void)?, details: (() -> Void)? = nil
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
    return bookActions(item, book: book, context: context, onDeleteImported: onDeleteImported, details: details)
      .map(\.action)
  }

  func bookActions(_ item: ReadableItem, book: UserListBook, context: LibraryItemActionContext,
                   onDeleteImported: ((ReadableItem) -> Void)? = nil, details: (() -> Void)? = nil)
    -> [(kind: LibraryItemMenuAction, action: AppContextAction)]
  {
    libraryItemMenuEntries(
      item: item, context: context, canSelect: canSelect, canDeleteImported: onDeleteImported != nil
    ).enumerated().map { index, entry in
      (entry.action, AppContextAction(
        id: String(index), title: entry.title, enabled: entry.enabled,
        destructive: entry.action == .deleteImported || entry.action == .deleteDownload,
        dividerBefore: entry.dividerBefore
      ) {
        if entry.action == .bookPage, let details { details(); return }
        performLibraryItemMenuAction(
          entry.action, item: item, context: context,
          onDeleteImported: { item in
            if let onDeleteImported { self.pendingRemoval = (item, onDeleteImported) }
          },
          onSelect: { _ in self.select(ModelStringSet([book.entry.itemId])) })
      })
    }
  }
  private func rebuild() throws {
    if booksKey != books {
      next = books.nextToRead()
      coverItems = books.prefix(4).map { $0.item ?? $0.entry.asReadableItem() }
      flight?.checkBooks(flightIDs)
      filterPanels = listFilterPanels(books)
      listItems = books.compactMap(\.item)
      booksKey = books
    }
    caption = list.headerCaption(books)
    switch list.kind {
    case .Finished: summary = books.finishedSummaryLine()
    case .ServerCollection: summary = books.seriesSummaryLine()
    default: summary = books.summaryLine()
    }
    facts = UserListFacts(list: list, books: books, summary: summary)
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
      books: books, kind: list.kind, ratings: ratings, numbered: list.isReadingOrder, hideFinished: list.hideFinished,
      canAddBooks: onAddBooks != nil, narrowing: narrowing, onDevice: onDeviceItemIds)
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
          readingStatusProvider: { (progress[$0.id] ?? nil).readingStatus() }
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
      let read = list.kind == .Finished
      let line = try isSeries
        ? book.seriesRowLine(everyBookIsRead: read)
        : book.rowLine(showSource: mixesSources, everyBookIsRead: read)
      return Book(
        id: textKey("book:\(book.entry.itemId)" + (count > 1 ? ":\(count)" : "")), book: book,
        number: list.isReadingOrder ? position + 1 : nil, isNext: isNext, isSeries: isSeries,
        title: book.item?.libraryBookTitle() ?? book.entry.title,
        line: [isNext ? "Next" : nil, ratings[book.entry.itemId]?.mark, line].compactMap { $0 }.joined(separator: " · "))
    }
    selectableIds = ModelStringSet(shown.map { $0.book.entry.itemId })
    if let selection {
      if !canSelect { select(nil) }
      else if !selection.allSatisfy(selectableIds.contains) { select(selection) }
    }
    let count = appCount(Int32(clamping: shown.count))
    headingCount = narrowed != nil || shown.count < books.count ? "\(count) of \(appCount(Int32(clamping: books.count)))" : count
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
      case .Finished: emptyLine = "A book you finish lands here by itself."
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
          ? "Pick titles from your library."
          : "Nothing here yet, or nothing your library holds."
      }
    }
    revision += 1
  }
}
