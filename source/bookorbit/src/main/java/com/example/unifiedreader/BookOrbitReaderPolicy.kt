package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.data.bookorbit.BookOrbitLibrary
import com.example.unifiedreader.feature.reader.comics.ComicReaderProgressStore
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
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

// The session survives restart. A receipt belongs only to the position saved with it.
private const val POSITION_FILE = "bookorbit.positionFile"

fun ReaderProgressSnapshot.bookOrbitPositionPreferences(item: ReadableItem): Map<String, String> {
    val file = item.remoteFileId
    return if (item.sourceType == orbitSource && syncState == SyncState.DIRTY && file != null) {
        mapOf(POSITION_FILE to "$updatedAtEpochMillis:$file")
    } else emptyMap()
}

internal fun ReaderProgressSnapshot.originFile(session: ReaderSessionSnapshot?): String? =
    session?.preferences?.get(POSITION_FILE)?.takeIf { it.startsWith("$updatedAtEpochMillis:") }?.substringAfter(':')

internal fun ReaderSessionStore.replacePositionFile(item: ReadableItem, safe: ReaderProgressSnapshot) {
    // Don't overwrite the preferences or file of a reader save racing the catalogue write.
    beginProgressPull().use { pull ->
        pull.applyIfCurrent(item.id) {
            val current = getSession(item) ?: return@applyIfCurrent
            if (getProgress(item) == safe) {
                val preferences = current.preferences + safe.bookOrbitPositionPreferences(item)
                replaceSession(item.id, current.copy(pageCount = null, preferences = preferences))
            }
        }
    }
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
        override fun finishOnSave(item: ReadableItem, atEnd: Boolean, explicit: Boolean) =
            if (item.sourceType == orbitSource) explicit else delegate.finishOnSave(item, atEnd, explicit)

        override fun savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Boolean) =
            savePage(item, pageIndex, pageCount, isFinished, null)

        override fun savePage(
            item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Boolean, journalVisit: Long?,
        ) {
            val predict = item.sourceType == orbitSource && pageCount > 0 && !isFinished
            val predicted = if (predict && delegate.loadPage(item.copy(pageCount = pageCount)) != pageIndex) {
                store.sessionFlow.value.reachesFinish(item, (pageIndex + 1).toDouble() / pageCount * PERCENT_SCALE)
            } else isFinished
            delegate.savePage(item, pageIndex, pageCount, predicted, journalVisit)
        }
    }
}
