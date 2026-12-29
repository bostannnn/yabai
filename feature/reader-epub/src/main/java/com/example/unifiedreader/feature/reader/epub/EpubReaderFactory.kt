package com.example.unifiedreader.feature.reader.epub

import android.net.Uri
import androidx.compose.runtime.CompositionLocalProvider
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderChrome
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.formatReaderFactory
import com.example.unifiedreader.feature.reader.preferences.ReaderDisplayPreferences
import com.example.unifiedreader.feature.translation.LocalTranslationService
import com.example.unifiedreader.feature.translation.TranslationService
import com.example.unifiedreader.journal.JournalReadingSessionRecorder

fun epubReaderFactory(
    sessionStore: ReaderSessionStore,
    journalReadingSessionRecorder: JournalReadingSessionRecorder? = null,
    documentUriProvider: suspend (ReadableItem) -> Uri? = { null },
    displayPreferences: ReaderDisplayPreferences = ReaderDisplayPreferences(),
    translation: TranslationService? = null,
): ReaderScreenFactory = formatReaderFactory(
    FormatType.EPUB,
    chrome = ReaderChrome.Immersive,
) { item, onBack, navigationActions ->
    val highlights = rememberEpubHighlights(store = null, item, displayPreferences.pageColor)
    CompositionLocalProvider(LocalEpubHighlights provides highlights) {
        EpubReaderScreen(
            item = item,
            sessionStore = sessionStore,
            journalReadingSessionRecorder = journalReadingSessionRecorder,
            documentUriProvider = documentUriProvider,
            displayPreferences = displayPreferences,
            onBack = onBack,
            onCompletionRequested = navigationActions.onRequestCompletion,
            // Match the service selected by this app composition in Settings.
            translation = LocalTranslationService.current ?: translation,
        )
    }
}
