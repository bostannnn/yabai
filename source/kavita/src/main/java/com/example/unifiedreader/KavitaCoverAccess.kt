package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.covers.KAVITA_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.KAVITA_LEGACY_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.RemoteCoverStorageDirectory
import javax.inject.Inject

class KavitaCoverAccess @Inject constructor(
    private val credentialStore: KavitaCredentialStore,
) : SourceCoverAccess {
    override fun remoteCoverUrl(item: ReadableItem): String? = rewriteRemoteAssetUrlForActiveServer(
        url = item.coverUrl,
        session = credentialStore.activeSessionFor(item),
    )

    override fun backfillTarget(item: ReadableItem): DownloadedRemoteCoverBackfillTarget = DownloadedRemoteCoverBackfillTarget(
        storage = RemoteCoverStorageDirectory(
            storageDirectoryName = KAVITA_COVER_DIRECTORY_NAME,
            legacyDirectoryName = KAVITA_LEGACY_COVER_DIRECTORY_NAME,
        ),
        baseFileName = item.remoteCacheFileName("cover"),
        legacyBaseFileNames = item.remoteLegacyCacheFileNames(
            extension = "cover",
            session = credentialStore.activeSessionFor(item),
        ),
    )
}
