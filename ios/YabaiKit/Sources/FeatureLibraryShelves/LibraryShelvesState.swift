import CoreModel
import FeatureLibrary

public struct LibraryShelvesInput: Hashable, Sendable, ModelCopying {
  public var selectedSource: SourceType
  public var items: [ReadableItem]
  public var progressByItemId: ModelStringMap<ItemProgressSummary>
  public init(
    selectedSource: SourceType, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>
  ) {
    self.selectedSource = selectedSource
    self.items = items
    self.progressByItemId = progressByItemId
  }
}
public struct ContinueReadingShelfItem: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var progress: ItemProgressSummary
  public init(item: ReadableItem, progress: ItemProgressSummary) {
    self.item = item
    self.progress = progress
  }
}
public struct NextInSeriesShelfItem: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var currentItem: ReadableItem
  public var lastActivityAtEpochMillis: Int64
  public init(item: ReadableItem, currentItem: ReadableItem, lastActivityAtEpochMillis: Int64) {
    self.item = item
    self.currentItem = currentItem
    self.lastActivityAtEpochMillis = lastActivityAtEpochMillis
  }
}
public struct RecentlyFinishedShelfItem: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var progress: ItemProgressSummary
  public init(item: ReadableItem, progress: ItemProgressSummary) {
    self.item = item
    self.progress = progress
  }
}
public struct LibraryShelvesState: Hashable, Sendable, ModelCopying {
  public var continueReading: [ContinueReadingShelfItem]
  public var nextInSeries: [NextInSeriesShelfItem]
  public var recentlyFinished: [RecentlyFinishedShelfItem]
  public var pile: [LibraryPileEntry]
  public var isLoading: Bool
  public init(
    continueReading: [ContinueReadingShelfItem] = [], nextInSeries: [NextInSeriesShelfItem] = [],
    recentlyFinished: [RecentlyFinishedShelfItem] = [], pile: [LibraryPileEntry] = [],
    isLoading: Bool = false
  ) {
    self.continueReading = continueReading
    self.nextInSeries = nextInSeries
    self.recentlyFinished = recentlyFinished
    self.pile = pile
    self.isLoading = isLoading
  }
  public var hasContent: Bool {
    !continueReading.isEmpty || !nextInSeries.isEmpty || !recentlyFinished.isEmpty
  }
  public func allItems() -> [ReadableItem] {
    distinctBy(
      continueReading.map(\.item) + nextInSeries.flatMap { [$0.item, $0.currentItem] }
        + recentlyFinished.map(\.item)
    ) { textKey($0.id) }
  }
  public func asLoading() -> Self { copy { $0.isLoading = true } }
  public func ready() -> Self { copy { $0.isLoading = false } }
  public static func placeholderLoading() -> Self { Self(isLoading: true) }
}
