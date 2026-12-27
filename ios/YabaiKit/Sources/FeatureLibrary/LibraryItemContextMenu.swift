import CoreModel
import FeatureReaderPreferences
import YabaiUI

public enum LibraryItemMenuAction: Hashable, Sendable {
  case bookPage, download, deleteDownload, downloading, addToList
  case markRead(Bool)
  case deleteImported, select
  case direction(ComicReadingDirection)
  case readerMode(ComicReaderMode)
}
public struct LibraryItemMenuEntry: Hashable, Sendable {
  public let action: LibraryItemMenuAction
  public let title: String
  public let enabled: Bool
  public let dividerBefore: Bool
  public init(
    _ action: LibraryItemMenuAction, _ title: String, enabled: Bool = true,
    dividerBefore: Bool = false
  ) {
    self.action = action
    self.title = title
    self.enabled = enabled
    self.dividerBefore = dividerBefore
  }
}
public func libraryItemMenuEntries(
  item: ReadableItem, context: LibraryItemActionContext,
  canSelect: Bool, canDeleteImported: Bool
) -> [LibraryItemMenuEntry] {
  var result: [LibraryItemMenuEntry] = [.init(.bookPage, "Book page")]
  for file in libraryBookFileActions(item: item, actionContext: context) {
    switch file {
    case .Download: result.append(.init(.download, "Download"))
    case .RemoveDownload: result.append(.init(.deleteDownload, "Remove download"))
    case .Downloading: result.append(.init(.downloading, "Downloading", enabled: false))
    case .RemoveImported: break
    }
  }
  if context.onAddToList != nil { result.append(.init(.addToList, "Add to list")) }
  if let read = libraryBookReadAction(item: item, progress: context.progressByItemId[item.id]) {
    result.append(
      .init(
        .markRead(read == .MarkFinished), read == .MarkFinished ? "Mark finished" : "Mark unread"))
  }
  if context.seriesReadingDirectionFor(item) != nil {
    result += ComicReadingDirection.allCases.map {
      .init(.direction($0), "Direction: \($0.wordsLabel)")
    }
  }
  if context.seriesReaderModeFor(item) != nil {
    result += ComicReaderMode.allCases.map { .init(.readerMode($0), "Open as: \($0.label)") }
  }
  if item.isLocalImport && canDeleteImported {
    result.append(.init(.deleteImported, "Remove from library"))
  }
  if canSelect { result.append(.init(.select, "Select", dividerBefore: true)) }
  return result
}
extension LibraryScreenState {
  package func pileActions(for item: ReadableItem, details: @escaping () -> Void) -> [AppContextAction] {
    let entries = libraryItemMenuEntries(
      item: item, context: effectiveContext.withWindowBadges(pileBadges),
      canSelect: canSelect(item), canDeleteImported: callbacks.onDeleteImported != nil)
    let quick = AppContextAction(id: "book-actions", title: "Book actions") { [weak self] in self?.quickBook = item }
    return [quick] + libraryContextActions(entries) { [weak self] action in
      if action == .bookPage { details() }
      else { self?.perform(action, item: item) }
    }
  }

  public func menuEntries(for item: ReadableItem) -> [LibraryItemMenuEntry] {
    libraryItemMenuEntries(
      item: item, context: effectiveContext,
      canSelect: selectableItems.contains { textEquals($0.id, item.id) },
      canDeleteImported: callbacks.onDeleteImported != nil)
  }
  public func perform(_ action: LibraryItemMenuAction, item: ReadableItem) {
    performLibraryItemMenuAction(
      action, item: item, context: effectiveContext,
      onDeleteImported: { deleteImportedItem = $0 }, onSelect: { startSelection(item: $0) })
  }

  public func contextActions(for item: ReadableItem) -> [AppContextAction] {
    libraryContextActions(menuEntries(for: item)) { [weak self] action in
      self?.perform(action, item: item)
    }
  }
}

@MainActor func libraryContextActions(
  _ entries: [LibraryItemMenuEntry], perform: @escaping @MainActor (LibraryItemMenuAction) -> Void
) -> [AppContextAction] {
  entries.enumerated().map { index, entry in
    AppContextAction(
      id: String(index), title: entry.title, enabled: entry.enabled,
      destructive: entry.action == .deleteImported || entry.action == .deleteDownload,
      dividerBefore: entry.dividerBefore
    ) { perform(entry.action) }
  }
}

@MainActor public func performLibraryItemMenuAction(
  _ action: LibraryItemMenuAction, item: ReadableItem,
  context: LibraryItemActionContext, onDeleteImported: (ReadableItem) -> Void,
  onSelect: (ReadableItem) -> Void
) {
  switch action {
  case .bookPage: context.onOpenItemPage(item)
  case .download: context.onDownloadItem(item)
  case .deleteDownload: context.onDeleteDownloadedItem(item)
  case .downloading: break
  case .addToList: context.onAddToList?(item)
  case .markRead(let value): context.onSetReadStatus(item, value)
  case .deleteImported: onDeleteImported(item)
  case .select: onSelect(item)
  case .direction(let value): context.onSeriesDirectionSelected(item, value)
  case .readerMode(let value): context.onSeriesReaderModeSelected(item, value)
  }
}
