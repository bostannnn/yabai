package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotation
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotationsApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.feature.annotations.highlightReceipt
import com.example.unifiedreader.feature.annotations.HighlightProjection
import io.ktor.http.HttpStatusCode

/** Only a successful, unfiltered book list can confirm absence. Access errors preserve receipts. */
internal class OrbitHighlightChecks {
    private val checked = mutableMapOf<String, Set<String>?>()

    suspend fun confirm(
        api: BookOrbitAnnotationsApi, items: List<ReadableItem>, local: List<AnnotationEntity>, seen: Set<String>,
    ) {
        val missing = local.filter {
            val linked = it.remoteId != null && it.remoteId !in seen && it.syncState != SyncState.LOCAL_ONLY.name
            linked && (it.waitingHighlight || !it.highlightReceipt.unavailable)
        }.mapTo(hashSetOf()) { it.itemId }
        for (item in items) {
            if (item.id in missing) checked[item.id] = api.visibleIds(item)
        }
    }

    fun missing(row: AnnotationEntity): AnnotationEntity? {
        val ids = checked[row.itemId]
        return when {
            row.itemId !in checked || row.remoteId in ids.orEmpty() -> row
            !row.waitingHighlight && ids != null -> null
            // Do not probe a settled, denied book again until a hub row or an open-book read returns.
            else -> row.availability(true)
        }
    }
}

private suspend fun BookOrbitAnnotationsApi.visibleIds(item: ReadableItem): Set<String>? = try {
    bookHighlights(item).mapTo(hashSetOf()) { it.id.toString() }
} catch (failure: BookOrbitApiException) {
    val denied = failure.statusCode == HttpStatusCode.Forbidden.value || failure.statusCode == HttpStatusCode.NotFound.value
    if (!denied || failure.errorCode == "API_KEY_READ_ONLY") throw failure
    null
}

internal suspend fun BookOrbitAnnotationsApi.bookHighlights(item: ReadableItem): List<BookOrbitAnnotation> {
    val result = getAnnotations(item.bookId)
    val ids = hashSetOf<Long>()
    for (row in result) {
        val id = row.id
        requireOrbit(row.bookId == item.bookId && id != null && id > 0 && ids.add(id))
        row.epubMark()
    }
    return result
}

internal suspend fun BookOrbitAnnotationsApi.projections(
    item: ReadableItem, remote: List<BookOrbitAnnotation>,
): Map<String, HighlightProjection> {
    val originals = remote.filter { it.epubMark() && it.bookFileId != item.fileId }.associateBy { it.id }
    if (originals.isEmpty()) return emptyMap()
    return getAnnotations(item.bookId, item.fileId).mapNotNull { projected ->
        val original = originals[projected.id] ?: return@mapNotNull null
        val cfi = projected.cfi?.takeIf { it.isNotBlank() } ?: return@mapNotNull null
        val correctFile = projected.bookId == item.bookId && projected.bookFileId == item.fileId
        if (!correctFile || !projected.drawable() || original.text != projected.text) return@mapNotNull null
        projected.id.toString() to HighlightProjection(item.fileId.toString(), cfi, original.bookFileId?.toString(), original.cfi)
    }.toMap()
}
