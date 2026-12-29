package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.feature.library.covers.BOOKORBIT_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.library.covers.RemoteCoverStorageDirectory
import javax.inject.Inject
import javax.inject.Singleton

private val storage = RemoteCoverStorageDirectory(BOOKORBIT_COVER_DIRECTORY_NAME)
private fun ReadableItem.coverName() = remoteCacheFileName("cover", fileKey = remoteFileId)

class BookOrbitCoverAccess @Inject constructor(
    private val store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
) : SourceCoverAccess {
    override fun remoteCoverUrl(item: ReadableItem) =
        rewriteRemoteAssetUrlForActiveServer(item.coverUrl, store.activeSessionFor(item))

    override fun backfillTarget(item: ReadableItem) =
        DownloadedRemoteCoverBackfillTarget(storage, item.coverName(), emptyList())

    // Build the request from the configured address and numeric ID, never from a cached URL.
    internal suspend fun thumbnail(address: String, session: BookOrbitStoredSession, item: ReadableItem): ByteArray =
        server.api(address, session).media.downloadThumbnail(item.thumbnailId())

    private fun ReadableItem.thumbnailId(): Long {
        val id = if (isSeriesContainer()) coverUrl?.substringBefore('?')?.substringBeforeLast("/thumbnail")
            ?.substringAfterLast('/') else remoteId
        return checkNotNull(id?.toLongOrNull())
    }
}

@Singleton
class BookOrbitCoverRepository @Inject constructor(
    store: BookOrbitCredentialStore,
    private val access: BookOrbitCoverAccess,
    resolver: RemoteCoverCacheResolver,
) : SourceCoverRepository<BookOrbitStoredSession, String>(SourceType.BOOKORBIT, storage, store, { it }, resolver) {
    override val usesRemoteDisplayFallback = false
    override fun ReadableItem.coverCacheFileName() = coverName()
    override fun ReadableItem.legacyCoverCacheFileNames(session: BookOrbitStoredSession?) = emptyList<String>()
    override suspend fun downloadCover(api: String, session: BookOrbitStoredSession, item: ReadableItem) =
        access.thumbnail(api, session, item)
}
