package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.ReadableItem

/** A source's temporary reader documents, separate from explicit downloads. */
interface SourceDocumentReadCache {
    fun hasCachedDocument(item: ReadableItem): Boolean
    suspend fun documentUriForReading(item: ReadableItem): Uri?
}
