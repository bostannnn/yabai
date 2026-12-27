import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences

public final class AppComicReaderModeController: Sendable {
  private let preferencesStore: any ComicReaderModePreferencesStore
  private let writer = SerialWriter()
  private let readerSessionStore: any ReaderSessionStore
  private let readableItemRepository: any ReadableItemRepository

  public init(
    preferencesStore: any ComicReaderModePreferencesStore,
    readerSessionStore: any ReaderSessionStore, readableItemRepository: any ReadableItemRepository
  ) {
    self.preferencesStore = preferencesStore
    self.readerSessionStore = readerSessionStore
    self.readableItemRepository = readableItemRepository
  }

  var currentPreferences: ComicReaderModePreferences { preferencesStore.preferencesFlow.value }

  public func observePreferences(updateState: @escaping AppUiStateUpdater) async {
    await observePreferences(updateState: updateState, alreadyPublished: nil)
  }

  func observePreferences(
    updateState: @escaping AppUiStateUpdater, alreadyPublished: ComicReaderModePreferences?
  ) async {
    await observeComicPreferences(
      alreadyPublished: alreadyPublished, loaded: preferencesStore.hasLoadedPreferencesFlow,
      preferences: preferencesStore.preferencesFlow, items: readableItemRepository.observeItems(),
      sessions: readerSessionStore.sessionByItemIdFlow,
      publish: { preferences in
        updateState {
          var state = $0
          state.comicReaderModePreferences = preferences
          return state
        }
      },
      reconcile: { [preferencesStore, readerSessionStore] preferences, items, sessions in
        let plan = buildComicReaderModeReconciliationPlan(
          preferences: preferences, items: items,
          itemOverridesByItemId: sessions.comicOverrides { restoreComicReaderModeOverride(session: $0) })
        guard !plan.isEmpty else { return }
        for (key, value) in plan.seriesOverrideUpdatesByKey {
          try Task.checkCancellation()
          try await preferencesStore.setSeriesModeOverride(seriesKey: key, mode: value)
        }
        for (id, value) in plan.itemOverrideUpdatesByItemId {
          try Task.checkCancellation()
          readerSessionStore.updateSession(
            itemId: id, pageCount: nil, preferences: [ComicsReaderModeKey: value?.rawValue ?? ""])
        }
      })
  }

  public func onLibraryModeSelected(scope: TaskScope, libraryId: String, mode: ComicReaderMode) {
    writer.enqueue(on: scope) { [preferencesStore] in
      try await preferencesStore.setLibraryMode(libraryId: libraryId, mode: mode)
    }
  }

  public func onSeriesModeSelected(scope: TaskScope, item: ReadableItem, mode: ComicReaderMode) {
    guard let key = item.comicSeriesPreferenceKey() else { return }
    let normalized = normalizeComicSeriesModeOverride(
      item: item, selectedMode: mode, preferences: preferencesStore.preferencesFlow.value)
    writer.enqueue(on: scope) { [preferencesStore] in
      try await preferencesStore.setSeriesModeOverride(seriesKey: key, mode: normalized)
    }
  }

  public func effectiveSeriesMode(
    item: ReadableItem, currentPreferences: ComicReaderModePreferences
  ) -> ComicReaderMode? {
    guard item.isSeriesContainer(), item.comicSeriesPreferenceKey() != nil else { return nil }
    return resolveInheritedComicReaderMode(item: item, preferences: currentPreferences)
  }
}
