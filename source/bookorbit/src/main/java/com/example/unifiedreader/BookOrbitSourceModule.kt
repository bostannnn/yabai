package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.lists.QueuedWantToRead
import com.example.unifiedreader.feature.lists.ServerShelfStore
import dagger.Binds
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import dagger.multibindings.IntoMap
import dagger.multibindings.IntoSet
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class BookOrbitSourceModule {
    @Binds
    abstract fun catalog(service: BookOrbitCatalogSyncService): BookOrbitCatalogSyncer

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun bookOrbit(source: AppBookOrbitRemoteSource): RemoteSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun coverDataSource(source: BookOrbitCoverRepository): RemoteCoverDataSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun coverAccess(source: BookOrbitCoverAccess): SourceCoverAccess

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun healthCheck(source: BookOrbitServer): RemoteSourceHealthCheck

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun downloadDataSource(source: BookOrbitContentRepository): RemoteItemDownloadDataSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun description(source: BookOrbitBookDescriptionSource): RemoteBookDescriptionSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun documentReadCache(source: BookOrbitDocumentReadCache): SourceDocumentReadCache

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun progressSync(source: BookOrbitProgressSyncService): SourceProgressSync

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.BOOKORBIT)
    abstract fun journalPusher(source: BookOrbitSourceJournalPusher): SourceRemoteJournalPusher

    @Module
    @InstallIn(SingletonComponent::class)
    abstract class Lists {
        @Binds
        @IntoSet
        abstract fun wantToRead(mirror: BookOrbitWantToRead): QueuedWantToRead

        companion object {
            @Provides
            @Singleton
            @IntoMap
            @RemoteSourceKey(SourceType.BOOKORBIT)
            fun provideServerListStores(shelves: BookOrbitShelfStore): List<ServerShelfStore> = listOf(shelves)
        }
    }

    @Module
    @InstallIn(SingletonComponent::class)
    object Pages {
        @Provides
        @IntoMap
        @RemoteSourceKey(SourceType.BOOKORBIT)
        fun comicPages(source: BookOrbitPageSource): SourceComicPages = SourceComicPages(source)
    }

    companion object {
        @Provides
        @IntoMap
        @RemoteSourceKey(SourceType.BOOKORBIT)
        fun readingStatus(source: BookOrbitReadingStatusWriter): ReadingStatusWriter = source

        @Provides
        @IntoMap
        @RemoteSourceKey(SourceType.BOOKORBIT)
        fun provideAddressPreference(store: BookOrbitCredentialStore): RemoteServerAddressPreference =
            SourceSessionServerAddressPreference(store) { it.copy(activeBaseUrl = null) }

        @Provides
        @Singleton
        fun provideBookOrbitCredentialStore(@ApplicationContext context: Context): BookOrbitCredentialStore =
            SharedPreferencesBookOrbitCredentialStore(context)
    }
}
