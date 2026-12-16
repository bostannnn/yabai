import AppCore
import CoreCommon
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
#if os(iOS)
import FeatureReaderEPUB
#endif
import FeatureReaderPDF
import FeatureTranslation
import Foundation
import SwiftUI

extension AppStores {
  func documentProvider() -> @Sendable (ReadableItem) async throws -> URL? {
    ReaderDocumentResolver(
      localDocumentRepository: documents, remoteDownloadDataSources: downloadSources,
      documentReadCaches: contributions.documentReadCaches
    ).resolve
  }

  @MainActor func readerFactories(
    scope: TaskScope, config: YabaiAppConfiguration, translation: TranslationService
  ) -> [any ReaderScreenFactory] {
    let recorder = RemoteAwareJournalReadingSessionRecorder(delegate: journal)
    let progress = JournalRecordingComicReaderProgressStore(
      delegate: comicSession, journalEventRecorder: journal, visitStartedAt: work.readerVisitStartedAt,
      scope: scope, clock: config.clock)
    let books = JournalRecordingReaderSessionStore(
      delegate: sessions, journalEventRecorder: journal, visitStartedAt: work.readerVisitStartedAt, scope: scope)
    let provider = documentProvider()
    let display = preferences.display
    var readers: [any ReaderScreenFactory] = [
      comicsReaderFactory(
        pageSource: pages, progressStore: progress, preferencesStore: comicSession, scope: scope,
        journalReadingSessionRecorder: recorder, pageNumberPreferences: display.pageNumbers)
    ]
    #if os(iOS)
    readers.append(epubReaderFactory(
      sessionStore: books, scope: scope, journalReadingSessionRecorder: recorder,
      documentUriProvider: provider, displayPreferences: display, translation: translation,
      fontsDirectory: config.fonts, cachesDirectory: config.caches,
      translationOverlay: { AnyView(ReaderTranslationOverlay(session: $0, service: translation)) }))
    #if DEBUG && targetEnvironment(simulator)
      // Exercise ReaderHost's normal missing-factory path on a disposable, generated EPUB.
      if SyntheticLibrarySeeder.journalFixture != nil,
        ProcessInfo.processInfo.environment["YABAI_WITHHOLD_EPUB"] == "1" {
        readers.removeLast()
      }
    #endif
    #endif
    readers.append(pdfReaderFactory(
      sessionStore: books, scope: scope, journalReadingSessionRecorder: recorder,
      documentUriProvider: provider, pageNumberPreferences: display.pageNumbers))
    return readers
  }
}
