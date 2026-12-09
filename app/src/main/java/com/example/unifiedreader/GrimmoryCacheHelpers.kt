package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem

internal fun ReadableItem.grimmoryCacheFileName(
    extension: String,
    coverUrl: String? = this.coverUrl,
): String = remoteCacheFileName(extension = extension, coverUrl = coverUrl, fileKey = remoteFileId)

internal fun ReadableItem.grimmoryLegacyCacheFileNames(
    extension: String,
    session: StoredSourceSession? = null,
): List<String> = remoteLegacyCacheFileNames(extension = extension, session = session, fileKey = remoteFileId)
