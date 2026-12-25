import CoreModel
import FeatureReaderPreferences

public struct LibraryItemActionContext: Sendable, ModelCopying {
  public var progressByItemId: ModelStringMap<ItemProgressSummary>
  public var locallyAvailableItemIds: ModelStringSet
  public var downloadableItemIds: ModelStringSet
  public var deletableDownloadedItemIds: ModelStringSet
  public var sourceUnreachable: Bool
  public var downloadingItemIds: ModelStringSet
  public var seriesReadingDirectionFor: @Sendable (ReadableItem) -> ComicReadingDirection?
  public var onSeriesDirectionSelected: @Sendable (ReadableItem, ComicReadingDirection) -> Void
  public var seriesReaderModeFor: @Sendable (ReadableItem) -> ComicReaderMode?
  public var onSeriesReaderModeSelected: @Sendable (ReadableItem, ComicReaderMode) -> Void
  public var onDownloadItem: @Sendable (ReadableItem) -> Void
  public var onDeleteDownloadedItem: @Sendable (ReadableItem) -> Void
  public var onSetReadStatus: @Sendable (ReadableItem, Bool) -> Void
  public var onOpenItemPage: @Sendable (ReadableItem) -> Void
  public var onAddToList: (@Sendable (ReadableItem) -> Void)?
  public var listsContaining: @MainActor @Sendable (ReadableItem) -> [LibraryItemListMembership]
  public var onOpenList: @Sendable (String) -> Void
  public var readingOrderCard: LibraryReadingOrderCard?
  public init(
    progressByItemId: ModelStringMap<ItemProgressSummary> = [:],
    locallyAvailableItemIds: ModelStringSet = [], downloadableItemIds: ModelStringSet = [],
    deletableDownloadedItemIds: ModelStringSet = [], downloadingItemIds: ModelStringSet = [],
    sourceUnreachable: Bool = false,
    seriesReadingDirectionFor: @escaping @Sendable (ReadableItem) -> ComicReadingDirection? = { _ in
      nil
    },
    onSeriesDirectionSelected: @escaping @Sendable (ReadableItem, ComicReadingDirection) -> Void = {
      _, _ in
    }, seriesReaderModeFor: @escaping @Sendable (ReadableItem) -> ComicReaderMode? = { _ in nil },
    onSeriesReaderModeSelected: @escaping @Sendable (ReadableItem, ComicReaderMode) -> Void = {
      _, _ in
    }, onDownloadItem: @escaping @Sendable (ReadableItem) -> Void = { _ in },
    onDeleteDownloadedItem: @escaping @Sendable (ReadableItem) -> Void = { _ in },
    onSetReadStatus: @escaping @Sendable (ReadableItem, Bool) -> Void = { _, _ in },
    onOpenItemPage: @escaping @Sendable (ReadableItem) -> Void = { _ in },
    onAddToList: (@Sendable (ReadableItem) -> Void)? = nil,
    listsContaining: @escaping @MainActor @Sendable (ReadableItem) -> [LibraryItemListMembership] = { _ in []
    }, onOpenList: @escaping @Sendable (String) -> Void = { _ in },
    readingOrderCard: LibraryReadingOrderCard? = nil
  ) {
    self.progressByItemId = progressByItemId
    self.locallyAvailableItemIds = locallyAvailableItemIds
    self.downloadableItemIds = downloadableItemIds
    self.deletableDownloadedItemIds = deletableDownloadedItemIds
    self.sourceUnreachable = sourceUnreachable
    self.downloadingItemIds = downloadingItemIds
    self.seriesReadingDirectionFor = seriesReadingDirectionFor
    self.onSeriesDirectionSelected = onSeriesDirectionSelected
    self.seriesReaderModeFor = seriesReaderModeFor
    self.onSeriesReaderModeSelected = onSeriesReaderModeSelected
    self.onDownloadItem = onDownloadItem
    self.onDeleteDownloadedItem = onDeleteDownloadedItem
    self.onSetReadStatus = onSetReadStatus
    self.onOpenItemPage = onOpenItemPage
    self.onAddToList = onAddToList
    self.listsContaining = listsContaining
    self.onOpenList = onOpenList
    self.readingOrderCard = readingOrderCard
  }
}
public struct LibraryReadingOrderCard: Sendable, ModelCopying {
  public var item: ReadableItem
  public var progress: ItemProgressSummary?
  public var overline: String
  public var readLabel: String
  public var thenLine: String?
  public var onRead: @Sendable () -> Void
  public var onOpenList: @Sendable () -> Void
  public init(
    item: ReadableItem, progress: ItemProgressSummary?, overline: String, readLabel: String,
    thenLine: String?, onRead: @escaping @Sendable () -> Void,
    onOpenList: @escaping @Sendable () -> Void
  ) {
    self.item = item
    self.progress = progress
    self.overline = overline
    self.readLabel = readLabel
    self.thenLine = thenLine
    self.onRead = onRead
    self.onOpenList = onOpenList
  }
}
public struct LibraryItemListMembership: Hashable, Sendable, ModelCopying {
  public var listId: String
  public var name: String
  public var line: String
  public init(listId: String, name: String, line: String) {
    self.listId = listId
    self.name = name
    self.line = line
  }
}
extension LibraryItemActionContext {
  public func isOutOfReach(item: ReadableItem) -> Bool {
    sourceUnreachable && item.sourceType != .LOCAL && item.issueCount == nil && !isDownloaded(item: item)
  }
  public func isDownloaded(item: ReadableItem) -> Bool { locallyAvailableItemIds.contains(item.id) }
}

extension LibraryItemListMembership {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.listId) == textKey(rhs.listId)
      && textKey(lhs.name) == textKey(rhs.name)
      && textKey(lhs.line) == textKey(rhs.line)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.listId))
    hasher.combine(textKey(self.name))
    hasher.combine(textKey(self.line))
  }
}
