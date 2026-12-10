package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

/**
 * Each server's parts, in `SourceType` declaration order, so a new server's parts are included without editing
 * this file. Download sources each match only their own server's items, so their order does not matter.
 */
@Module
@InstallIn(SingletonComponent::class)
object RemoteSourceContributionsModule {
    @Provides
    fun provideSourceRemoteJournalPushers(
        sources: Map<SourceType, @JvmSuppressWildcards SourceRemoteJournalPusher>,
    ): List<SourceRemoteJournalPusher> = SourceType.entries.mapNotNull(sources::get)

    @Provides
    fun provideRemoteSourceHealthChecks(
        sources: Map<SourceType, @JvmSuppressWildcards RemoteSourceHealthCheck>,
    ): List<RemoteSourceHealthCheck> = SourceType.entries.mapNotNull(sources::get)

    @Provides
    fun provideRemoteItemDownloadDataSources(
        sources: Map<SourceType, @JvmSuppressWildcards RemoteItemDownloadDataSource>,
    ): List<RemoteItemDownloadDataSource> = SourceType.entries.mapNotNull(sources::get)

    @Provides
    fun provideSourceProgressSyncs(
        sources: Map<SourceType, @JvmSuppressWildcards SourceProgressSync>,
    ): List<SourceProgressSync> = SourceType.entries.mapNotNull(sources::get)

    @Provides
    @Singleton
    fun provideCompositeComicPageSource(
        localComicPageSource: LocalComicPageSource,
        downloadedRemoteComicPageSource: DownloadedRemoteComicPageSource,
        remotePageSources: Map<SourceType, @JvmSuppressWildcards SourceComicPages>,
        cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher,
    ): CompositeComicPageSource = CompositeComicPageSource(
        localComicPageSource = localComicPageSource,
        downloadedRemoteComicPageSource = downloadedRemoteComicPageSource,
        remotePageSources = remotePageSources,
        cacheInvalidationDispatcher = cacheInvalidationDispatcher,
    )
}
