import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences

public final class AppComicReadingDirectionController: Sendable {
  private let preferencesStore: any ComicReadingDirectionPreferencesStore
  private let writer = SerialWriter()
  private let readerSessionStore: any ReaderSessionStore
  private let readableItemRepository: any ReadableItemRepository

  public init(
    preferencesStore: any ComicReadingDirectionPreferencesStore,
    readerSessionStore: any ReaderSessionStore, readableItemRepository: any ReadableItemRepository
  ) {
    self.preferencesStore = preferencesStore
    self.readerSessionStore = readerSessionStore
    self.readableItemRepository = readableItemRepository
  }

  var currentPreferences: ComicReadingDirectionPreferences { preferencesStore.preferencesFlow.value }

  public func observePreferences(updateState: @escaping AppUiStateUpdater) async {
    await observePreferences(updateState: updateState, alreadyPublished: nil)
  }

  func observePreferences(
    updateState: @escaping AppUiStateUpdater, alreadyPublished: ComicReadingDirectionPreferences?
  ) async {
    await observeComicPreferences(
      alreadyPublished: alreadyPublished, loaded: preferencesStore.hasLoadedPreferencesFlow,
      preferences: preferencesStore.preferencesFlow, items: readableItemRepository.observeItems(),
      sessions: readerSessionStore.sessionByItemIdFlow,
      publish: { preferences in
        updateState {
          var state = $0
          state.comicReadingDirectionPreferences = preferences
          return state
        }
      },
      reconcile: { [preferencesStore, readerSessionStore] preferences, items, sessions in
        let plan = buildComicReadingDirectionReconciliationPlan(
          preferences: preferences, items: items,
          itemOverridesByItemId: sessions.comicOverrides { restoreComicReadingDirectionOverride(session: $0) })
        guard !plan.isEmpty else { return }
        for (key, value) in plan.seriesOverrideUpdatesByKey {
          try Task.checkCancellation()
          try await preferencesStore.setSeriesDirectionOverride(seriesKey: key, direction: value)
        }
        for (id, value) in plan.itemOverrideUpdatesByItemId {
          try Task.checkCancellation()
          readerSessionStore.updateSession(
            itemId: id, pageCount: nil, preferences: [ComicsReadingDirectionKey: value?.rawValue ?? ""])
        }
      })
  }

  public func onLibraryDirectionSelected(scope: TaskScope, libraryId: String, direction: ComicReadingDirection) {
    writer.enqueue(on: scope) { [preferencesStore] in
      try await preferencesStore.setLibraryDirection(libraryId: libraryId, direction: direction)
    }
  }

  public func onSeriesDirectionSelected(scope: TaskScope, item: ReadableItem, direction: ComicReadingDirection) {
    guard let key = item.comicSeriesPreferenceKey() else { return }
    let normalized = normalizeComicSeriesDirectionOverride(
      item: item, selectedDirection: direction, preferences: preferencesStore.preferencesFlow.value)
    writer.enqueue(on: scope) { [preferencesStore] in
      try await preferencesStore.setSeriesDirectionOverride(seriesKey: key, direction: normalized)
    }
  }

  public func effectiveSeriesDirection(
    item: ReadableItem, currentPreferences: ComicReadingDirectionPreferences
  ) -> ComicReadingDirection? {
    guard item.isSeriesContainer(), item.comicSeriesPreferenceKey() != nil else { return nil }
    return resolveInheritedComicReadingDirection(item: item, preferences: currentPreferences)
  }
}
