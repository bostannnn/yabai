import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import SwiftUI

public struct ComicsReaderFactory: ReaderScreenFactory {
  public let id: String
  public let chrome = ReaderChrome.Immersive
  private let source: any ComicPageSource
  private let progress: any ComicReaderProgressStore
  private let preferences: any ComicReaderPreferencesStore
  private let recorder: (any JournalReadingSessionRecorder)?
  private let pageNumbers: any ReaderPageNumberPreferencesStore
  private let scope: TaskScope
  public init(pageSource: any ComicPageSource, progressStore: any ComicReaderProgressStore,
    preferencesStore: any ComicReaderPreferencesStore, scope: TaskScope,
    journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
    pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
    id: String = "comics") {
    source = pageSource; progress = progressStore; preferences = preferencesStore; self.scope = scope
    recorder = journalReadingSessionRecorder; pageNumbers = pageNumberPreferences; self.id = id
  }
  public func supports(item: ReadableItem) -> Bool { item.format == .CBZ || item.format == .CBR }
  public func content(item: ReadableItem, onBack: @escaping @MainActor () -> Void,
    navigationActions: ReaderNavigationActions) -> some View {
    ComicsReaderScreen(item: item, pageSource: source, progressStore: progress, preferencesStore: preferences,
      scope: scope, journalReadingSessionRecorder: recorder, pageNumberPreferences: pageNumbers, onBack: onBack,
      openMode: navigationActions.currentOpenMode, readerWorkCoordinator: navigationActions.readerWorkCoordinator,
      onNextItemRequested: navigationActions.onRequestCompletion)
  }
}
@MainActor public func comicsReaderFactory(pageSource: any ComicPageSource,
  progressStore: any ComicReaderProgressStore, preferencesStore: any ComicReaderPreferencesStore,
  scope: TaskScope, journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
  pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore()) -> ComicsReaderFactory {
  .init(pageSource: pageSource, progressStore: progressStore, preferencesStore: preferencesStore, scope: scope,
    journalReadingSessionRecorder: journalReadingSessionRecorder, pageNumberPreferences: pageNumberPreferences)
}
