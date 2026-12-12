import CoreModel
import FeatureLibrary
import FeatureReaderCore

public struct AppReaderNextItemResolver: Sendable {
  private let assembler: AppLibraryStateAssembler
  private let store: any ReaderSessionStore
  private let series: LibrarySeriesContinuationResolver
  private let ordered: LibraryOrderedItemContinuationResolver

  public init(
    libraryStateAssembler: AppLibraryStateAssembler, readerSessionStore: any ReaderSessionStore,
    seriesContinuationResolver: LibrarySeriesContinuationResolver = .init(),
    orderedItemContinuationResolver: LibraryOrderedItemContinuationResolver = .init()
  ) {
    assembler = libraryStateAssembler
    store = readerSessionStore
    series = seriesContinuationResolver
    ordered = orderedItemContinuationResolver
  }

  public func nextUnreadAfter(
    currentItem: ReadableItem, items: [ReadableItem], orderedItemIds: [String] = []
  ) throws -> ReadableItem? {
    let progress = try assembler.summaries(items, from: store)
    if !orderedItemIds.isEmpty {
      let byID = ModelStringMap(items.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
      return ordered.nextUnreadAfter(
        currentItem: currentItem, orderedItems: orderedItemIds.compactMap { byID[$0] },
        progressByItemId: progress)
    }
    return series.nextUnreadAfter(currentItem: currentItem, items: items, progressByItemId: progress)
  }
}
