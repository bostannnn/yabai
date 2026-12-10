package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.covers.RemoteCoverStorageDirectory

/** Session-aware cover addressing and cache names supplied by a server. */
interface SourceCoverAccess {
    fun remoteCoverUrl(item: ReadableItem): String?
    fun backfillTarget(item: ReadableItem): DownloadedRemoteCoverBackfillTarget
}

data class DownloadedRemoteCoverBackfillTarget(
    val storage: RemoteCoverStorageDirectory,
    val baseFileName: String,
    val legacyBaseFileNames: List<String>,
)
