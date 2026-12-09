package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.kavita.KtorKavitaApi
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.lists.ServerWantToRead
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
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
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.plus

@Module
@InstallIn(SingletonComponent::class)
abstract class KavitaSourceModule {
    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.KAVITA)
    abstract fun kavita(source: AppKavitaRemoteSource): RemoteSource

    companion object {
        @Provides
        @Singleton
        fun provideKavitaCredentialStore(
            @ApplicationContext context: Context,
        ): KavitaCredentialStore = SharedPreferencesKavitaCredentialStore(context)

        @Provides
        fun provideKavitaApiFactory(
            httpClient: HttpClient,
        ): KavitaApiFactory = KavitaApiFactory { baseUrl ->
            KtorKavitaApi(
                httpClient = httpClient,
                baseUrl = baseUrl,
            )
        }

        @Provides
        @Singleton
        fun provideKavitaCatalogSyncService(
            kavitaApiFactory: KavitaApiFactory,
            remoteCatalogWriter: RemoteCatalogWriter,
            readerSessionStore: ReaderSessionStore,
            journalRepository: JournalRepository,
        ): KavitaCatalogSyncer = KavitaCatalogSyncService(
            kavitaApiFactory = kavitaApiFactory,
            remoteCatalogWriter = remoteCatalogWriter,
            readerSessionStore = readerSessionStore,
            journalRepository = journalRepository,
        )

        @Provides
        @Singleton
        fun provideKavitaCoverRepository(
            kavitaApiFactory: KavitaApiFactory,
            kavitaCredentialStore: KavitaCredentialStore,
            coverCacheResolver: RemoteCoverCacheResolver,
        ): KavitaCoverDataSource = KavitaCoverRepository(
            kavitaApiFactory = kavitaApiFactory,
            kavitaCredentialStore = kavitaCredentialStore,
            coverCacheResolver = coverCacheResolver,
        )

        @Provides
        @Singleton
        fun provideKavitaProgressSyncService(
            kavitaApiFactory: KavitaApiFactory,
            kavitaCredentialStore: KavitaCredentialStore,
            readerSessionStore: ReaderSessionStore,
        ): KavitaProgressSyncService = KavitaProgressSyncService(
            kavitaApiFactory = kavitaApiFactory,
            kavitaCredentialStore = kavitaCredentialStore,
            readerSessionStore = readerSessionStore,
        )

        @Provides
        @Singleton
        fun provideKavitaPageSource(
            kavitaApiFactory: KavitaApiFactory,
            kavitaCredentialStore: KavitaCredentialStore,
            remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
            previewStore: PersistentComicPagePreviewStore,
            readerWorkCoordinator: ReaderWorkCoordinator,
            @ApplicationScope applicationScope: CoroutineScope,
            appDispatchers: AppDispatchers,
        ): KavitaPageSource = KavitaPageSource(
            kavitaApiFactory = kavitaApiFactory,
            kavitaCredentialStore = kavitaCredentialStore,
            remoteSourceConnectivityPolicy = remoteSourceConnectivityPolicy,
            previewStore = previewStore,
            readerWorkCoordinator = readerWorkCoordinator,
            scope = applicationScope + appDispatchers.io,
        )

        @Provides
        fun provideServerWantToRead(adapter: KavitaWantToReadAdapter): ServerWantToRead = adapter

        @Provides
        fun provideKavitaRemoteSourceHealthCheck(
            kavitaApiFactory: KavitaApiFactory,
            kavitaCredentialStore: KavitaCredentialStore,
        ): KavitaRemoteSourceHealthCheck = KavitaRemoteSourceHealthCheck(
            kavitaApiFactory = kavitaApiFactory,
            kavitaCredentialStore = kavitaCredentialStore,
        )
    }
}
