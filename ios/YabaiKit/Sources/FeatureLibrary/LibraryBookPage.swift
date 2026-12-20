import CoreModel
import FeatureReaderPreferences
import Foundation
import Observation
import YabaiUI

public struct LibraryBookTagExpansion: Codable, Equatable, Sendable {
  public var row: String
  public var values: [String]
  public init(row: String, values: [String]) { self.row = row; self.values = values }
}
public struct LibraryBookPageSavedState: Codable, Equatable, Sendable {
  public var itemIDs: [String]
  public var description: LibraryExpandableTextSavedState
  public var unfoldedTags: [LibraryBookTagExpansion]
  public init(itemIDs: [String] = [], description: LibraryExpandableTextSavedState = .init(), unfoldedTags: [LibraryBookTagExpansion] = []) {
    self.itemIDs = itemIDs; self.description = description; self.unfoldedTags = unfoldedTags
  }
}
public enum LibraryBookPageAction: Hashable, Sendable {
  case markFinished, markUnread, download, downloading, onDevice, addToList
  public var label: String {
    switch self {
    case .markFinished: "Mark finished"
    case .markUnread: "Mark unread"
    case .download: "Download"
    case .downloading: "Downloading"
    case .onDevice: "On device"
    case .addToList: "Add to list"
    }
  }
  var icon: AppIcons {
    switch self {
    case .markFinished: .Check
    case .markUnread: .History
    case .download: .Download
    case .downloading: .HourglassTop
    case .onDevice: .DownloadDone
    case .addToList: .Checklist
    }
  }
  public var enabled: Bool { self != .downloading }
}

/// The sheet owns its stack; the app only supplies catalog snapshots and mounts LibraryBookPage.
@MainActor @Observable public final class LibraryBookPageState {
  public private(set) var stack: [ReadableItem] = []
  // Keep the reading position only for the lifetime of this sheet. A related
  // book can link back to the same title, so distinguish visits by depth.
  private struct ReturnPoint {
    let id: String
    let offset: CGFloat
    let synopsis: LibraryExpandableTextSavedState
    let tags: [LibraryBrowseRow: [String]]
  }
  @ObservationIgnored private var returnPoints: [ReturnPoint] = []
  @ObservationIgnored var scrollOffset: CGFloat = 0
  public private(set) var relatedPool: [ReadableItem]
  public private(set) var actionContext: LibraryItemActionContext
  public private(set) var revision = 0
  private(set) var openingDownloads = false
  @ObservationIgnored package var onDownloads: (() -> Void)?
  var heroTitleAboveViewport = false
  var headerTitle: String? { heroTitleAboveViewport ? (try? pageText())?.title : nil }
  var related = LibraryBookPageRelated()
  var coverColors = LibraryCoverColorsState()
  public private(set) var description: LibraryBookDescriptionOwner?
  public let expandable = LibraryExpandableTextState(text: "")
  public var confirmRemove = false
  public var tagSheet: LibraryTagSortSheetState?
  var unfoldedRows: [LibraryBrowseRow: [String]] = [:]
  @ObservationIgnored public var onOpen: (ReadableItem) -> Void
  @ObservationIgnored public var onDeleteImported: (ReadableItem) -> Void
  @ObservationIgnored public var onDismiss: () -> Void
  @ObservationIgnored package var canFilterByTag: (LibraryBrowseChip) -> Bool = { _ in true }
  @ObservationIgnored public var onFilterByTag: ((LibraryBrowseChip) -> Void)?
  @ObservationIgnored public var onSeeAllInSeries: ((ReadableItem) -> Void)?
  @ObservationIgnored public var coverURL: LibraryCoverURLProvider = { item, _ in item.coverUrl }
  @ObservationIgnored public var nowMillis: () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }
  // Nonisolated producer bridges the pre-existing Sendable action context without a detached task.
  nonisolated private let requests = CurrentValueFlow<BookPageOpenRequest?>(nil)
  @ObservationIgnored private var consumedRequest: UUID?
  public init(relatedPool: [ReadableItem] = [], actionContext: LibraryItemActionContext = .init(),
              onOpen: @escaping (ReadableItem) -> Void = { _ in },
              onDeleteImported: @escaping (ReadableItem) -> Void = { _ in },
              onDismiss: @escaping () -> Void = {},
              onFilterByTag: ((LibraryBrowseChip) -> Void)? = nil,
              onSeeAllInSeries: ((ReadableItem) -> Void)? = nil) {
    self.relatedPool = relatedPool; self.actionContext = actionContext
    self.onOpen = onOpen; self.onDeleteImported = onDeleteImported; self.onDismiss = onDismiss
    self.onFilterByTag = onFilterByTag; self.onSeeAllInSeries = onSeeAllInSeries
  }
  public var item: ReadableItem? { stack.last }
  public var isPresented: Bool { item != nil }
  public var canGoBack: Bool { stack.count > 1 }
  public var saved: LibraryBookPageSavedState { .init(itemIDs: stack.map(\.id), description: expandable.saved,
    unfoldedTags: LibraryBrowseRow.allCases.compactMap { row in unfoldedRows[row].map { .init(row: row.rawValue, values: $0) } }) }
  public func restore(_ saved: LibraryBookPageSavedState, items: [ReadableItem]) {
    returnPoints.removeAll()
    stack = saved.itemIDs.compactMap { id in items.first { textEquals($0.id, id) } }
    changedBook(); expandable.saved = saved.description
    for expansion in saved.unfoldedTags {
      if let row = LibraryBrowseRow(rawValue: expansion.row) { unfoldedRows[row] = expansion.values }
    }
  }
  public nonisolated func requestOpen(_ item: ReadableItem) { requests.set(.init(id: UUID(), item: item)) }
  public func observeOpenRequests() async {
    do {
      for try await request in requests {
        try Task.checkCancellation()
        guard let request, consumedRequest != request.id else { continue }
        consumedRequest = request.id
        open(request.item)
      }
    } catch { /* The view owns cancellation; a later mount gets a fresh subscription. */ }
  }
  /// Use this same context on the grid, reading card, shelves and See all.
  public func openingContext(_ context: LibraryItemActionContext) -> LibraryItemActionContext {
    context.copy { value in value.onOpenItemPage = { [weak self] item in self?.requestOpen(item) } }
  }
  public func open(_ item: ReadableItem) {
    returnPoints.removeAll()
    stack = [item]
    changedBook()
  }
  public func showRelated(_ item: ReadableItem) {
    if let current = self.item {
      returnPoints.append(.init(id: current.id, offset: scrollOffset, synopsis: expandable.saved, tags: unfoldedRows))
    }
    stack.append(item)
    changedBook()
  }
  public func back() {
    guard canGoBack else { return }
    stack.removeLast()
    changedBook()
    // A catalogue update can remove an intermediate book while the sheet is open.
    while let point = returnPoints.popLast() {
      guard let item, textEquals(item.id, point.id) else { continue }
      scrollOffset = point.offset
      expandable.saved = point.synopsis
      unfoldedRows = point.tags
      break
    }
  }
  public func close() {
    guard isPresented else { return }
    returnPoints.removeAll()
    stack = []; changedBook(); onDismiss()
  }
  private func changedBook() {
    scrollOffset = 0
    heroTitleAboveViewport = false
    openingDownloads = false
    revision += 1; related = .init(); coverColors = .init(); confirmRemove = false; tagSheet = nil; unfoldedRows = [:]
    description = item.map(LibraryBookDescriptionOwner.init)
    expandable.update(item?.description.map(plainTextDescription) ?? "")
    expandable.saved = .init()
  }
  /// Call with the same three pools used by the ported host lookup. A removed current book closes all.
  public func update(sourceItems: [ReadableItem], items: [ReadableItem] = [], shelfItems: [ReadableItem] = [],
                     actionContext: LibraryItemActionContext) {
    self.actionContext = actionContext
    guard let item else { relatedPool = sourceItems + items; return }
    guard let model = libraryBookPageHostModel(itemId: item.id, sourceItems: sourceItems, items: items, shelfItems: shelfItems) else {
      close(); return
    }
    relatedPool = model.relatedPool
    description?.updateCatalog(item: model.item)
    stack = stack.compactMap { old in
      libraryBookPageHostModel(itemId: old.id, sourceItems: sourceItems, items: items, shelfItems: shelfItems)?.item
    }
    revision += 1
  }
  public func resolveRelated() async throws {
    guard let item else { return }
    let ticket = revision
    let value = await Self.computeRelated(item, relatedPool)
    try Task.checkCancellation()
    if ticket == revision { related = value }
  }
  @concurrent private static func computeRelated(_ item: ReadableItem, _ pool: [ReadableItem]) async -> LibraryBookPageRelated {
    libraryBookPageRelated(item: item, pool: pool)
  }
  func pageText() throws -> LibraryBookPageText? {
    guard let item else { return nil }
    return try libraryBookPageText(item: item, progress: progress, seriesPosition: related.seriesPosition,
                                   nowMillis: nowMillis(), description: description?.text ?? item.description)
  }
  public var primaryLabel: String? { (try? pageText())?.primaryAction }
  public var progress: ItemProgressSummary? { item.flatMap { actionContext.progressByItemId[$0.id] } }
  var primaryDisplayLabel: String? {
    guard let label = primaryLabel else { return nil }
    guard let progress, !progress.isComplete, progress.hasStarted, progress.chapter == nil,
      let page = progress.currentPage, let total = progress.pageCount, page > 0, page <= total,
      item?.isSeriesContainer == false else { return label }
    return "Continue · page \(page)"
  }

  /// Keep the native sheet and its contents alive until the closing zoom finishes.
  func finishDismissal() {
    let next = openingDownloads ? onDownloads : nil
    close()
    next?()
  }

  public var actions: [LibraryBookPageAction] {
    guard let item else { return [] }
    var result: [LibraryBookPageAction] = []
    if let read = libraryBookReadAction(item: item, progress: progress) {
      result.append(read == .MarkFinished ? .markFinished : .markUnread)
    }
    for file in libraryBookFileActions(item: item, actionContext: actionContext) {
      if file == .Download { result.append(.download) }
      if file == .Downloading { result.append(.downloading) }
    }
    if !item.isLocalImport, onDownloads != nil, actionContext.isDownloaded(item: item),
       !result.contains(.download), !result.contains(.downloading) { result.append(.onDevice) }
    if actionContext.onAddToList != nil { result.append(.addToList) }
    return result
  }
  var removals: [LibraryBookFileAction] {
    item.map { libraryBookFileActions(item: $0, actionContext: actionContext).filter(\.isRemoval) } ?? []
  }
  public var showsMarkUnread: Bool { item.map { libraryBookCanMarkUnread(item: $0, progress: progress) } ?? false }
  public func perform(_ action: LibraryBookPageAction) {
    guard let item, actions.contains(action) || (action == .markUnread && showsMarkUnread) else { return }
    switch action {
    case .markFinished: actionContext.onSetReadStatus(item, true)
    case .markUnread: actionContext.onSetReadStatus(item, false)
    case .download: actionContext.onDownloadItem(item)
    case .addToList: actionContext.onAddToList?(item)
    case .downloading: break
    case .onDevice: openingDownloads = true
    }
  }
  public func openPrimary() { guard let item else { return }; onOpen(item); close() }
  public func seeAllInSeries() { guard let item, let onSeeAllInSeries else { return }; onSeeAllInSeries(item); close() }
  public func filterByTag(_ chip: LibraryBrowseChip) {
    guard canFilterByTag(chip), let onFilterByTag else { return }; onFilterByTag(chip); close()
  }
  public func openList(_ id: String) { actionContext.onOpenList(id); close() }
  public func removeImported() {
    guard confirmRemove, let item, removals.contains(.RemoveImported) else { return }
    confirmRemove = false; onDeleteImported(item); close()
  }
  func remove(_ action: LibraryBookFileAction) {
    guard let item, removals.contains(action) else { return }
    if action == .RemoveImported { confirmRemove = true }
    else { actionContext.onDeleteDownloadedItem(item) }
  }
  func tagRows(sorting: LibraryTagSorting) -> [LibraryBookPageTagRow] {
    guard let text = try? pageText() else { return [] }
    let tags = libraryBookPageTagRows(genres: text.genres, tags: text.tags, locations: text.locations, sorting: sorting)
    var rows = tags.filter { $0.row == .GENRE } + tags.filter { $0.row != .GENRE }
    if let moods = item?.facetMetadata().moods, !moods.isEmpty {
      rows.append(.init(row: .MOOD, values: distinctBy(moods) { textKey(rootLower($0)) }))
    }
    return rows
  }
  func shownTags(_ row: LibraryBookPageTagRow) -> [String] {
    unfoldedRows[row.row]?.map(textKey) == row.values.map(textKey) ? row.values : Array(row.values.prefix(6))
  }
  func unfold(_ row: LibraryBookPageTagRow) { unfoldedRows[row.row] = row.values }
  public func sortTag(row: LibraryBrowseRow, value: String, context: LibraryTagSortingContext) {
    guard row != .GENRE, row != .MOOD, let item, let text = try? pageText() else { return }
    let key = textKey(libraryTagKey(value))
    let location = row == .SET_IN && !text.tags.contains { textKey(libraryTagKey($0)) == key }
      && text.locations.contains { textKey(libraryTagKey($0)) == key }
    tagSheet = .init(target: .init(source: item.sourceType, field: location ? .LOCATION : .TAG, name: value),
                     sorting: context.sortingFor(source: item.sourceType) ?? .init(), onSort: { context.onSort($0, $1) },
                     onFilterByTag: onFilterByTag == nil ? nil : { [weak self] in self?.filterByTag($0) },
                     onDismiss: { [weak self] in self?.tagSheet = nil })
  }
}

private struct BookPageOpenRequest: Equatable, Sendable { let id: UUID; let item: ReadableItem }
