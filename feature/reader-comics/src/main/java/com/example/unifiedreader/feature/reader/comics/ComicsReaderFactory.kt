package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.feature.reader.core.ReaderChrome
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import com.example.unifiedreader.feature.reader.core.formatReaderFactory
import com.example.unifiedreader.feature.reader.preferences.InMemoryReaderPageNumberPreferencesStore
import com.example.unifiedreader.feature.reader.preferences.ReaderPageNumberPreferencesStore
import com.example.unifiedreader.journal.JournalReadingSessionRecorder

fun comicsReaderFactory(
    pageSource: ComicPageSource,
    progressStore: ComicReaderProgressStore,
    preferencesStore: ComicReaderPreferencesStore,
    journalReadingSessionRecorder: JournalReadingSessionRecorder? = null,
    pageNumberPreferences: ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
): ReaderScreenFactory = formatReaderFactory(
    FormatType.CBZ, FormatType.CBR,
    chrome = ReaderChrome.Immersive,
) { item, onBack, navigationActions ->
    ComicsReaderScreen(
        item = item,
        pageSource = pageSource,
        progressStore = progressStore,
        preferencesStore = preferencesStore,
        journalReadingSessionRecorder = journalReadingSessionRecorder,
        pageNumberPreferences = pageNumberPreferences,
        onBack = onBack,
        openMode = navigationActions.currentOpenMode,
        readerWorkCoordinator = navigationActions.readerWorkCoordinator,
        onNextItemRequested = navigationActions.onRequestCompletion,
    )
}
