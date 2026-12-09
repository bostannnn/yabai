package com.example.unifiedreader

import javax.inject.Inject

/** Constructs identical app controllers for the collected server contracts. */
class RemoteSourceConnectionControllerFactory @Inject constructor(
    private val remoteCoverController: RemoteCoverController,
    private val sourceSyncTimes: SourceSyncTimeStore,
    remoteLibraryCacheStore: RemoteLibraryCacheStore,
    comicPageSourceCacheController: ComicPageSourceCacheController,
) {
    private val libraryLists = RemoteSourceLibraryLists(remoteLibraryCacheStore, comicPageSourceCacheController)

    fun create(source: RemoteSource): RemoteSourceConnectionController = RemoteSourceConnectionController(
        remoteSource = source,
        remoteCoverController = remoteCoverController,
        sourceSyncTimes = sourceSyncTimes,
        libraryLists = libraryLists,
    )
}
