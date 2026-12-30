package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.data.bookorbit.BookOrbitLibrary
import com.example.unifiedreader.feature.reader.comics.ComicReaderProgressStore
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore

private const val DEFAULT_FINISH = 98.0
private const val REAL_TOLERANCE = 0.00001

internal fun BookOrbitStoredSession.withThresholds(libraries: List<BookOrbitLibrary>) = copy(
    finishThresholds = libraries.mapNotNull { library ->
        val id = library.id ?: return@mapNotNull null
        val threshold = library.markAsFinishedPercentComplete?.takeIf(Double::isFinite) ?: DEFAULT_FINISH
        orbitSource.remoteLibraryId(id.toString()) to threshold.coerceIn(0.0, PERCENT_SCALE)
    }.toMap(),
)

internal fun BookOrbitStoredSession?.reachesFinish(item: ReadableItem, percentage: Double): Boolean {
    val threshold = this?.finishThresholds?.get(item.libraryId) ?: DEFAULT_FINISH
    val tolerance = if (threshold % 1.0 == 0.0) 0.0 else REAL_TOLERANCE
    return percentage >= threshold - tolerance
}

// ApplyReadStatusChangeUseCase saves a bare 100%. The readers themselves save a CFI or page.
internal val ReaderProgressSnapshot.markedRead: Boolean
    get() {
        val bare = locatorType == LocatorType.PERCENT && percent == 1.0
        return bare && isFinished && !isExplicitUnreadReset
    }

/** Wrap only reader saves. Explicit library actions and pulled statuses bypass prediction. */
class BookOrbitReaderPolicy(private val store: BookOrbitCredentialStore) {
    fun positions(delegate: ReaderSessionStore): ReaderSessionStore = object : ReaderSessionStore by delegate {
        override fun saveProgress(
            item: ReadableItem,
            locator: ReaderLocator,
            isFinished: Boolean,
            isExplicitUnreadReset: Boolean,
            syncState: SyncState,
            pageCount: Int?,
            updatedAtEpochMillis: Long,
        ) {
            val predicted = if (item.sourceType == orbitSource && !isExplicitUnreadReset && locator.percent != null) {
                store.sessionFlow.value.reachesFinish(item, checkNotNull(locator.percent) * PERCENT_SCALE)
            } else isFinished
            delegate.saveProgress(item, locator, predicted, isExplicitUnreadReset, syncState, pageCount, updatedAtEpochMillis)
        }
    }

    fun comics(delegate: ComicReaderProgressStore): ComicReaderProgressStore = object : ComicReaderProgressStore by delegate {
        override fun savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Boolean) =
            savePage(item, pageIndex, pageCount, isFinished, null)

        override fun savePage(
            item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Boolean, journalVisit: Long?,
        ) {
            val predicted = if (item.sourceType == orbitSource && pageCount > 0) {
                store.sessionFlow.value.reachesFinish(item, (pageIndex + 1).toDouble() / pageCount * PERCENT_SCALE)
            } else isFinished
            delegate.savePage(item, pageIndex, pageCount, predicted, journalVisit)
        }
    }
}
