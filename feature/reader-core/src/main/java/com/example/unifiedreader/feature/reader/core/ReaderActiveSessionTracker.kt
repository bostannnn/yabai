package com.example.unifiedreader.feature.reader.core

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.journal.JournalReadingSessionInput
import com.example.unifiedreader.journal.JournalReadingSessionRecorder
import com.example.unifiedreader.journal.JournalWriteQueue
import kotlinx.coroutines.CoroutineScope

class ReaderActiveSessionTracker(
    private val item: ReadableItem,
    private val recorder: JournalReadingSessionRecorder,
    scope: CoroutineScope,
    private val nowEpochMillis: () -> Long = System::currentTimeMillis,
) {
    private val writes = recorder.journalWrites ?: JournalWriteQueue(scope)
    // The final page may be saved after flushAndReset. Keep its generation until the next start.
    var journalVisit: Long? = null
        private set
    private var startedAtEpochMillis: Long? = null
    private var fromPage: Int? = null
    private var fromPercent: Double? = null

    fun start(
        page: Int?,
        percent: Double?,
    ) {
        if (startedAtEpochMillis != null) return
        journalVisit = recorder.journalWrites?.startVisit(item.id)
        startedAtEpochMillis = nowEpochMillis()
        fromPage = page
        fromPercent = percent
    }

    fun flushAndReset(
        page: Int?,
        percent: Double?,
        pageCount: Int?,
    ) {
        val startedAt = startedAtEpochMillis ?: return
        val endedAt = nowEpochMillis()
        startedAtEpochMillis = null
        val duration = endedAt - startedAt
        if (duration <= 0L) return
        val input = JournalReadingSessionInput(
            item = item,
            startedAtEpochMillis = startedAt,
            endedAtEpochMillis = endedAt,
            fromPage = fromPage,
            toPage = page,
            pageCount = pageCount ?: item.pageCount,
            fromPercent = fromPercent,
            toPercent = percent,
        )
        writes.submitVisit(item.id, "record reading session", journalVisit) { recorder.recordReadingSession(input) }
    }
}

/** Why a reader is leaving: closed with Back, sent to the background, or taken off the screen. */
enum class ReaderLeave { Close, Stop, Dispose }
