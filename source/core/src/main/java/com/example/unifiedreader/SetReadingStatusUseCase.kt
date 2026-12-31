package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.progressStatus
import javax.inject.Inject

enum class ReadingStatusAction(val setAside: LibraryReadingStatus?) {
    HOLD(LibraryReadingStatus.ON_HOLD),
    DROP(LibraryReadingStatus.DROPPED),
    RESUME(null),
}

enum class ReadingStatusResult { APPLIED, NOTHING_TO_CHANGE, UNSUPPORTED, SERVER_UNAVAILABLE }

fun interface ReadingStatusWriter {
    suspend fun write(books: List<ReadableItem>, action: ReadingStatusAction)
}

class SetReadingStatusUseCase @Inject constructor(
    private val database: UnifiedReaderDatabase,
    private val writers: Map<SourceType, @JvmSuppressWildcards ReadingStatusWriter>,
) {
    fun supports(source: SourceType): Boolean = source in writers

    suspend fun book(item: ReadableItem, action: ReadingStatusAction): ReadingStatusResult =
        applyTo(listOf(item), action)

    /** Pass the series members, not the synthetic root. Their saved places determine eligibility. */
    suspend fun series(
        issues: List<ReadableItem>,
        progressByItemId: Map<String, ItemProgressSummary>,
        action: ReadingStatusAction,
    ): ReadingStatusResult = applyTo(
        issues.distinctBy { it.id }.filter { progressByItemId[it.id].progressStatus() == LibraryReadingStatus.IN_PROGRESS },
        action,
    )

    private suspend fun applyTo(books: List<ReadableItem>, action: ReadingStatusAction): ReadingStatusResult {
        val source = books.firstOrNull()?.sourceType ?: return ReadingStatusResult.NOTHING_TO_CHANGE
        val writer = writers[source]
        val valid = books.all { it.sourceType == source && !it.isSeriesContainer() && it.remoteId != null }
        // BookOrbit can accept a prefix of a series. Publish only after every request has succeeded.
        return if (writer == null || !valid) ReadingStatusResult.UNSUPPORTED else runSuspendCatching {
            writer.write(books, action)
            database.readingStatusDao().setAside(books.map { it.id }, action.setAside)
            ReadingStatusResult.APPLIED
        }.getOrDefault(ReadingStatusResult.SERVER_UNAVAILABLE)
    }
}
