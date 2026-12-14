import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import SwiftUI

@MainActor public func pdfReaderFactory(sessionStore: any ReaderSessionStore, scope: ReaderTaskScope,
  journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
  documentUriProvider: @escaping @Sendable (ReadableItem) async throws -> URL? = { _ in nil },
  pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore()
) -> FormatReaderFactory<PdfReaderScreen> {
  formatReaderFactory(formats: [.PDF], chrome: .Immersive, id: "pdf") { item, onBack, actions in
    PdfReaderScreen(item: item, scope: scope, documentUriProvider: documentUriProvider,
      sessionStore: sessionStore, journalReadingSessionRecorder: journalReadingSessionRecorder,
      pageNumberPreferences: pageNumberPreferences, openMode: actions.currentOpenMode,
      onBack: onBack, onCompletionRequested: actions.onRequestCompletion)
  }
}
