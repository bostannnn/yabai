package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.lists.ServerShelfStore
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import dagger.multibindings.Multibinds

@Module
@InstallIn(SingletonComponent::class)
abstract class EmptyRemoteSourceContributionsModule {
    @Multibinds
    abstract fun documentReadCaches(): Map<SourceType, SourceDocumentReadCache>

    @Multibinds
    abstract fun remoteSources(): Map<SourceType, RemoteSource>

    @Multibinds
    abstract fun covers(): Map<SourceType, RemoteCoverDataSource>

    @Multibinds
    abstract fun coverAccess(): Map<SourceType, SourceCoverAccess>

    @Multibinds
    abstract fun descriptions(): Map<SourceType, RemoteBookDescriptionSource>

    @Multibinds
    abstract fun comicPages(): Map<SourceType, SourceComicPages>

    @Module
    @InstallIn(SingletonComponent::class)
    abstract class Operations {
        @Multibinds
        abstract fun healthChecks(): Map<SourceType, RemoteSourceHealthCheck>

        @Multibinds
        abstract fun downloads(): Map<SourceType, RemoteItemDownloadDataSource>

        @Multibinds
        abstract fun progressSyncs(): Map<SourceType, SourceProgressSync>

        @Multibinds
        abstract fun journalPushers(): Map<SourceType, SourceRemoteJournalPusher>

        @Multibinds
        abstract fun addressPreferences(): Map<SourceType, RemoteServerAddressPreference>

        @Multibinds
        abstract fun serverLists(): Map<SourceType, List<ServerShelfStore>>

        @Multibinds
        abstract fun readingStatusWriters(): Map<SourceType, ReadingStatusWriter>
    }
}
