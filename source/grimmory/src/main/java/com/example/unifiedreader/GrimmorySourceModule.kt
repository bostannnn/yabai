package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.grimmory.KtorGrimmoryApi
import com.example.unifiedreader.data.repository.CatalogJournal
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.lists.RoomServerShelfStore
import com.example.unifiedreader.feature.lists.ServerShelfStore
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import dagger.Binds
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import dagger.multibindings.IntoMap
import io.ktor.client.HttpClient
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class GrimmorySourceModule {
    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun readingStatus(source: GrimmoryReadingStatusWriter): ReadingStatusWriter

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun grimmory(source: AppGrimmoryRemoteSource): RemoteSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun coverDataSource(source: GrimmoryCoverDataSource): RemoteCoverDataSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun coverAccess(source: GrimmoryCoverAccess): SourceCoverAccess

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun healthCheck(source: GrimmoryRemoteSourceHealthCheck): RemoteSourceHealthCheck

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun downloadDataSource(source: GrimmoryContentRepository): RemoteItemDownloadDataSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun progressSync(source: GrimmoryProgressSyncService): SourceProgressSync

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun description(source: GrimmoryBookDescriptionSource): RemoteBookDescriptionSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun journalPusher(source: GrimmorySourceJournalPusher): SourceRemoteJournalPusher

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun documentReadCache(source: GrimmoryDocumentReadCache): SourceDocumentReadCache

    @Module
    @InstallIn(SingletonComponent::class)
    object Lists {
        @Provides
        @Singleton
        @IntoMap
        @RemoteSourceKey(SourceType.GRIMMORY)
        fun provideServerListStores(
            database: UnifiedReaderDatabase,
            magicShelves: GrimmoryMagicShelfClientAdapter,
            shelves: GrimmoryShelfClientAdapter,
        ): List<ServerShelfStore> = listOf(
            RoomServerShelfStore(dao = database.serverListDao(), client = magicShelves),
            RoomServerShelfStore(dao = database.serverListDao(), client = shelves),
        )
    }

    companion object {
        @Provides
        @IntoMap
        @RemoteSourceKey(SourceType.GRIMMORY)
        fun provideAddressPreference(store: GrimmoryCredentialStore): RemoteServerAddressPreference =
            SourceSessionServerAddressPreference(store) { it.copy(activeBaseUrl = null) }

        @Provides
        @Singleton
        fun provideGrimmoryCredentialStore(
            @ApplicationContext context: Context,
        ): GrimmoryCredentialStore = SharedPreferencesGrimmoryCredentialStore(context)

        @Provides
        fun provideGrimmoryApiFactory(
            httpClient: HttpClient,
        ): GrimmoryApiFactory = GrimmoryApiFactory { baseUrl ->
            KtorGrimmoryApi(
                httpClient = httpClient,
                baseUrl = baseUrl,
            )
        }

        @Provides
        @Singleton
        fun provideGrimmoryCatalogSyncService(
            grimmoryApiFactory: GrimmoryApiFactory,
            remoteCatalogWriter: RemoteCatalogWriter,
            readerSessionStore: ReaderSessionStore,
            database: UnifiedReaderDatabase,
            journal: CatalogJournal,
        ): GrimmoryCatalogSyncer = GrimmoryCatalogSyncService(
            grimmoryApiFactory = grimmoryApiFactory,
            remoteCatalogWriter = remoteCatalogWriter,
            readerSessionStore = readerSessionStore,
            syncUploads = GrimmoryCatalogSyncUploads(
                grimmoryApiFactory, readerSessionStore, journal.repository, journal.locks, database.readingStatusDao(),
            ),
        )

        @Provides
        @Singleton
        fun provideGrimmoryContentRepository(
            @ApplicationContext context: Context,
            grimmoryApiFactory: GrimmoryApiFactory,
            grimmoryCredentialStore: GrimmoryCredentialStore,
            cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher,
        ): GrimmoryContentRepository = GrimmoryContentRepository(
            context = context.applicationContext,
            grimmoryApiFactory = grimmoryApiFactory,
            grimmoryCredentialStore = grimmoryCredentialStore,
            cacheInvalidationDispatcher = cacheInvalidationDispatcher,
        )

        @Provides
        fun provideGrimmoryContentDataSource(
            repository: GrimmoryContentRepository,
        ): GrimmoryContentDataSource = repository

        @Provides
        @Singleton
        fun provideGrimmoryCoverRepository(
            grimmoryApiFactory: GrimmoryApiFactory,
            grimmoryCredentialStore: GrimmoryCredentialStore,
            coverCacheResolver: RemoteCoverCacheResolver,
        ): GrimmoryCoverDataSource = GrimmoryCoverRepository(
            grimmoryApiFactory = grimmoryApiFactory,
            grimmoryCredentialStore = grimmoryCredentialStore,
            coverCacheResolver = coverCacheResolver,
        )

        @Provides
        @Singleton
        fun provideGrimmoryProgressSyncService(
            grimmoryApiFactory: GrimmoryApiFactory,
            grimmoryCredentialStore: GrimmoryCredentialStore,
            readerSessionStore: ReaderSessionStore,
            database: UnifiedReaderDatabase,
        ): GrimmoryProgressSyncService = GrimmoryProgressSyncService(
            grimmoryApiFactory = grimmoryApiFactory,
            grimmoryCredentialStore = grimmoryCredentialStore,
            readerSessionStore = readerSessionStore,
            statuses = database.readingStatusDao(),
        )

        @Provides
        fun provideGrimmoryRemoteSourceHealthCheck(
            grimmoryApiFactory: GrimmoryApiFactory,
            grimmoryCredentialStore: GrimmoryCredentialStore,
        ): GrimmoryRemoteSourceHealthCheck = GrimmoryRemoteSourceHealthCheck(
            grimmoryApiFactory = grimmoryApiFactory,
            grimmoryCredentialStore = grimmoryCredentialStore,
        )
    }
}
