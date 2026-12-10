package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.stump.KtorStumpApi
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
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
abstract class StumpSourceModule {
    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun stump(source: AppStumpRemoteSource): RemoteSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun coverDataSource(source: StumpCoverDataSource): RemoteCoverDataSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun coverAccess(source: StumpCoverAccess): SourceCoverAccess

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun healthCheck(source: StumpRemoteSourceHealthCheck): RemoteSourceHealthCheck

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun downloadDataSource(source: StumpContentRepository): RemoteItemDownloadDataSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun progressSync(source: StumpProgressSyncService): SourceProgressSync

    @Module
    @InstallIn(SingletonComponent::class)
    object Pages {
        @Provides
        @IntoMap
        @RemoteSourceKey(SourceType.STUMP)
        fun comicPages(source: StumpPageSource): SourceComicPages = SourceComicPages(source)
    }

    companion object {
        @Provides
        @IntoMap
        @RemoteSourceKey(SourceType.STUMP)
        fun provideAddressPreference(store: StumpCredentialStore): RemoteServerAddressPreference =
            SourceSessionServerAddressPreference(store) { it.copy(activeBaseUrl = null) }

        @Provides
        @Singleton
        fun provideStumpCredentialStore(
            @ApplicationContext context: Context,
        ): StumpCredentialStore = SharedPreferencesStumpCredentialStore(context)

        @Provides
        fun provideStumpApiFactory(
            httpClient: HttpClient,
        ): StumpApiFactory = StumpApiFactory { baseUrl ->
            KtorStumpApi(
                httpClient = httpClient,
                baseUrl = baseUrl,
            )
        }

        @Provides
        @Singleton
        fun provideStumpCatalogSyncService(
            stumpApiFactory: StumpApiFactory,
            remoteCatalogWriter: RemoteCatalogWriter,
            readerSessionStore: ReaderSessionStore,
        ): StumpCatalogSyncer = StumpCatalogSyncService(
            stumpApiFactory = stumpApiFactory,
            remoteCatalogWriter = remoteCatalogWriter,
            readerSessionStore = readerSessionStore,
        )

        @Provides
        @Singleton
        fun provideStumpCoverRepository(
            stumpApiFactory: StumpApiFactory,
            stumpCredentialStore: StumpCredentialStore,
            coverCacheResolver: RemoteCoverCacheResolver,
        ): StumpCoverDataSource = StumpCoverRepository(
            stumpApiFactory = stumpApiFactory,
            stumpCredentialStore = stumpCredentialStore,
            coverCacheResolver = coverCacheResolver,
        )

        @Provides
        @Singleton
        fun provideStumpProgressSyncService(
            stumpApiFactory: StumpApiFactory,
            stumpCredentialStore: StumpCredentialStore,
            readerSessionStore: ReaderSessionStore,
        ): StumpProgressSyncService = StumpProgressSyncService(
            stumpApiFactory = stumpApiFactory,
            stumpCredentialStore = stumpCredentialStore,
            readerSessionStore = readerSessionStore,
        )

        @Provides
        @Singleton
        fun provideStumpPageSource(
            stumpApiFactory: StumpApiFactory,
            stumpCredentialStore: StumpCredentialStore,
            remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
            readerWorkCoordinator: ReaderWorkCoordinator,
            @ApplicationScope applicationScope: CoroutineScope,
            appDispatchers: AppDispatchers,
        ): StumpPageSource = StumpPageSource(
            stumpApiFactory = stumpApiFactory,
            stumpCredentialStore = stumpCredentialStore,
            remoteSourceConnectivityPolicy = remoteSourceConnectivityPolicy,
            readerWorkCoordinator = readerWorkCoordinator,
            scope = applicationScope + appDispatchers.io,
        )

        @Provides
        fun provideStumpRemoteSourceHealthCheck(
            stumpApiFactory: StumpApiFactory,
            stumpCredentialStore: StumpCredentialStore,
        ): StumpRemoteSourceHealthCheck = StumpRemoteSourceHealthCheck(
            stumpApiFactory = stumpApiFactory,
            stumpCredentialStore = stumpCredentialStore,
        )
    }
}
