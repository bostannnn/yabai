import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureTranslation
import Foundation
import SwiftUI

@MainActor public func epubReaderFactory(
    sessionStore: any ReaderSessionStore, scope: ReaderTaskScope,
    journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
    documentUriProvider: @escaping @Sendable (ReadableItem) async throws -> URL? = { _ in nil },
    displayPreferences: ReaderDisplayPreferences = ReaderDisplayPreferences(),
    translation: TranslationService? = nil, fontsDirectory: URL? = nil,
    cachesDirectory: URL = FileManager.default.temporaryDirectory,
    urlOpener: @escaping EpubExternalURLOpener = epubSystemURLOpener,
    translationOverlay: @escaping @MainActor (TranslationSession) -> AnyView = { _ in AnyView(EmptyView()) }
) -> FormatReaderFactory<EpubReaderScreen> {
    formatReaderFactory(formats: [.EPUB], chrome: .Immersive, id: "epub") { item, onBack, actions in
        EpubReaderScreen(item: item, scope: scope, sessionStore: sessionStore, documentUriProvider: documentUriProvider,
            cachesDirectory: cachesDirectory, displayPreferences: displayPreferences,
            journalReadingSessionRecorder: journalReadingSessionRecorder, translation: translation,
            fontsDirectory: fontsDirectory, urlOpener: urlOpener, translationOverlay: translationOverlay,
            onBack: onBack, onCompletionRequested: actions.onRequestCompletion)
    }
}
