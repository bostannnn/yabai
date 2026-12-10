package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.ReadableItem
import javax.inject.Inject

class GrimmoryDocumentReadCache @Inject constructor(
    private val cache: RemoteDocumentReadCache,
) : SourceDocumentReadCache {
    override fun hasCachedDocument(item: ReadableItem): Boolean = cache.hasCachedDocument(item)
    override suspend fun documentUriForReading(item: ReadableItem): Uri? = cache.documentUriForReading(item)
}
