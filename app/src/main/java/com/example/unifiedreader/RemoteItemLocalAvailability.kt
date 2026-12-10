package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.downloads.downloadDataSourceFor
import javax.inject.Inject
import kotlin.jvm.JvmSuppressWildcards

class RemoteItemLocalAvailability @Inject constructor(
    private val remoteDownloadDataSources: List<@JvmSuppressWildcards RemoteItemDownloadDataSource>,
    private val documentReadCaches: Map<SourceType, @JvmSuppressWildcards SourceDocumentReadCache> = emptyMap(),
) {
    fun hasStoredDocument(
        item: ReadableItem,
    ): Boolean = remoteDownloadDataSources.downloadDataSourceFor(item)
        ?.storedDocumentUri(item) != null ||
        documentReadCaches[item.sourceType]?.hasCachedDocument(item) == true

    fun canStoreDocument(
        item: ReadableItem,
    ): Boolean = remoteDownloadDataSources.downloadDataSourceFor(item) != null

    fun withoutStoredDocuments(
        items: List<ReadableItem>,
    ): List<ReadableItem> = items.filterNot(::hasStoredDocument)
}
