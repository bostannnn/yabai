package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.covers.GRIMMORY_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.GRIMMORY_LEGACY_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.RemoteCoverStorageDirectory
import javax.inject.Inject

class GrimmoryCoverAccess @Inject constructor(
    private val credentialStore: GrimmoryCredentialStore,
) : SourceCoverAccess {
    override fun remoteCoverUrl(item: ReadableItem): String? = rewriteRemoteAssetUrlForActiveServer(
        url = item.coverUrl,
        session = credentialStore.activeSessionFor(item),
    )

    override fun backfillTarget(item: ReadableItem): DownloadedRemoteCoverBackfillTarget = DownloadedRemoteCoverBackfillTarget(
        storage = RemoteCoverStorageDirectory(
            storageDirectoryName = GRIMMORY_COVER_DIRECTORY_NAME,
            legacyDirectoryName = GRIMMORY_LEGACY_COVER_DIRECTORY_NAME,
        ),
        baseFileName = item.grimmoryCacheFileName("cover"),
        legacyBaseFileNames = item.grimmoryLegacyCacheFileNames(
            extension = "cover",
            session = credentialStore.activeSessionFor(item),
        ),
    )
}
