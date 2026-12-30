package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.feature.reader.comics.ComicPageSource
import com.example.unifiedreader.feature.reader.comics.ComicsReaderSessionAdapter
import com.example.unifiedreader.feature.reader.comics.comicsReaderFactory
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import com.example.unifiedreader.feature.reader.epub.epubReaderFactory
import com.example.unifiedreader.feature.reader.pdf.pdfReaderFactory
import com.example.unifiedreader.feature.reader.preferences.ReaderDisplayPreferences
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.translation.TranslationService
import com.example.unifiedreader.journal.JournalEventRecorder
import com.example.unifiedreader.journal.JournalReadingSessionRecorder
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.plus

@Module
@InstallIn(SingletonComponent::class)
object AppReaderModule {
    @Provides
    @Singleton
    fun provideReaderFactories(
        comicPageSource: ComicPageSource,
        adapter: ComicsReaderSessionAdapter,
        orbitStore: BookOrbitCredentialStore,
        journalEventRecorder: JournalEventRecorder,
        journalReadingSessionRecorder: JournalReadingSessionRecorder,
        readerSessionStore: ReaderSessionStore,
        localDocumentRepository: LocalDocumentRepository,
        remoteDownloadDataSources: List<@JvmSuppressWildcards RemoteItemDownloadDataSource>,
        documentReadCaches: Map<SourceType, @JvmSuppressWildcards SourceDocumentReadCache>,
        readerDisplay: ReaderDisplayPreferences,
        readerWorkCoordinator: ReaderWorkCoordinator,
        translationService: TranslationService,
        @ApplicationScope applicationScope: CoroutineScope,
        appDispatchers: AppDispatchers,
    ): List<@JvmSuppressWildcards ReaderScreenFactory> = listOf(
        comicsReaderFactory(
            pageSource = comicPageSource,
            progressStore = BookOrbitReaderPolicy(orbitStore).comics(JournalRecordingComicReaderProgressStore(
                delegate = adapter,
                journalEventRecorder = journalEventRecorder,
                visitStartedAt = readerWorkCoordinator::readerVisitStartedAt,
                scope = applicationScope + appDispatchers.io,
            )),
            preferencesStore = adapter,
            journalReadingSessionRecorder = journalReadingSessionRecorder,
            pageNumberPreferences = readerDisplay.pageNumbers,
        ),
        epubReaderFactory(
            sessionStore = BookOrbitReaderPolicy(orbitStore).positions(JournalRecordingReaderSessionStore(
                delegate = readerSessionStore,
                journalEventRecorder = journalEventRecorder,
                visitStartedAt = readerWorkCoordinator::readerVisitStartedAt,
                scope = applicationScope + appDispatchers.io,
            )),
            journalReadingSessionRecorder = journalReadingSessionRecorder,
            documentUriProvider = { item ->
                localDocumentRepository.documentUriForReading(item)
                    ?: remoteDownloadDataSources.firstOrNull { dataSource ->
                        dataSource.supports(item)
                    }?.storedDocumentUri(item)
                    ?: documentReadCaches[item.sourceType]?.documentUriForReading(item)
            },
            displayPreferences = readerDisplay,
            translation = translationService,
        ),
        pdfReaderFactory(
            sessionStore = BookOrbitReaderPolicy(orbitStore).positions(JournalRecordingReaderSessionStore(
                delegate = readerSessionStore,
                journalEventRecorder = journalEventRecorder,
                visitStartedAt = readerWorkCoordinator::readerVisitStartedAt,
                scope = applicationScope + appDispatchers.io,
            )),
            journalReadingSessionRecorder = journalReadingSessionRecorder,
            documentUriProvider = { item ->
                localDocumentRepository.documentUriForReading(item)
                    ?: remoteDownloadDataSources.firstOrNull { dataSource ->
                        dataSource.supports(item)
                    }?.storedDocumentUri(item)
                    ?: documentReadCaches[item.sourceType]?.documentUriForReading(item)
            },
            pageNumberPreferences = readerDisplay.pageNumbers,
        ),
    )
}
