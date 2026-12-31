package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import com.example.unifiedreader.feature.library.progressStatus
import javax.inject.Inject
import kotlin.coroutines.coroutineContext

enum class ReadingStatusAction(val setAside: LibraryReadingStatus?) {
    HOLD(LibraryReadingStatus.ON_HOLD),
    DROP(LibraryReadingStatus.DROPPED),
    RESUME(null),
    RESET(null),
    FINISH(null),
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
        applyBooks(listOf(item), action)

    /** Pass the series members, not the synthetic root. Their saved places determine eligibility. */
    suspend fun series(
        issues: List<ReadableItem>,
        progressByItemId: Map<String, ItemProgressSummary>,
        action: ReadingStatusAction,
    ): ReadingStatusResult = applyBooks(
        issues.distinctBy { it.id }.filter { progressByItemId[it.id].progressStatus() == LibraryReadingStatus.IN_PROGRESS },
        action,
    )

    /** Publish each accepted request before starting the next one. Grimmory accepts the whole selection. */
    suspend fun applyBooks(
        books: List<ReadableItem>,
        action: ReadingStatusAction,
        onApplied: (List<ReadableItem>) -> Unit = {},
    ): ReadingStatusResult {
        val source = books.firstOrNull()?.sourceType ?: return ReadingStatusResult.NOTHING_TO_CHANGE
        val writer = writers[source]
        val valid = books.all { it.sourceType == source && !it.isSeriesContainer() && it.remoteId != null }
        return if (writer == null || !valid) ReadingStatusResult.UNSUPPORTED else {
            val batchSize = if (source == SourceType.BOOKORBIT) 1 else books.size
            writeBatches(books.chunked(batchSize), writer, action, onApplied)
        }
    }

    private suspend fun writeBatches(
        batches: List<List<ReadableItem>>,
        writer: ReadingStatusWriter,
        action: ReadingStatusAction,
        onApplied: (List<ReadableItem>) -> Unit,
    ): ReadingStatusResult {
        for (batch in batches) {
            val result = runSuspendCatching {
                writer.write(batch, action)
                val tap = if (LibraryPerfLog.ENABLED) coroutineContext[LibraryStatusPerf] else null
                if (tap == null) saveStatus(batch, action) else tap.database(batch.size) { saveStatus(batch, action) }
            }
            if (result.isFailure) return ReadingStatusResult.SERVER_UNAVAILABLE
            onApplied(batch)
        }
        return ReadingStatusResult.APPLIED
    }

    private suspend fun saveStatus(batch: List<ReadableItem>, action: ReadingStatusAction) {
        database.readingStatusDao().setAside(batch.map { it.id }, action.setAside)
    }
}
