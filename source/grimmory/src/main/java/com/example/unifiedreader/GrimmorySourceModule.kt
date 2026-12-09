package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.grimmory.KtorGrimmoryApi
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalRepository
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
    abstract fun grimmory(source: AppGrimmoryRemoteSource): RemoteSource

    companion object {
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
            journalRepository: JournalRepository,
        ): GrimmoryCatalogSyncer = GrimmoryCatalogSyncService(
            grimmoryApiFactory = grimmoryApiFactory,
            remoteCatalogWriter = remoteCatalogWriter,
            readerSessionStore = readerSessionStore,
            journalRepository = journalRepository,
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
        ): GrimmoryProgressSyncService = GrimmoryProgressSyncService(
            grimmoryApiFactory = grimmoryApiFactory,
            grimmoryCredentialStore = grimmoryCredentialStore,
            readerSessionStore = readerSessionStore,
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
