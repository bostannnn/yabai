package com.example.unifiedreader.feature.reader.core

import androidx.lifecycle.Lifecycle
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.journal.JournalReadingSessionInput
import com.example.unifiedreader.journal.JournalReadingSessionRecorder
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class ReaderSessionLifecycleTest {
    @Test
    fun `catching a closing book starts a second session without counting the closing time`() = runTest {
        val records = mutableListOf<JournalReadingSessionInput>()
        val recorder = object : JournalReadingSessionRecorder {
            override suspend fun recordReadingSession(input: JournalReadingSessionInput) {
                records += input
            }
        }
        val book = ReadableItem(
            id = "book", libraryId = "library", sourceType = SourceType.LOCAL, title = "Book", format = FormatType.PDF,
        )
        var now = 100L
        val tracker = ReaderActiveSessionTracker(book, recorder, this) { now }
        tracker.start(1, 0.1)
        now = 200L
        tracker.flushAndReset(2, 0.2, 10)
        now = 250L
        if (shouldResumeReaderSession(wasLeaving = true, leaving = false, state = Lifecycle.State.RESUMED)) {
            tracker.start(2, 0.2)
        }
        now = 400L
        tracker.flushAndReset(3, 0.3, 10)
        tracker.flushAndReset(3, 0.3, 10)
        testScheduler.runCurrent()

        assertEquals(listOf(100L to 200L, 250L to 400L), records.map { it.startedAtEpochMillis to it.endedAtEpochMillis })
        assertEquals(listOf(1 to 2, 2 to 3), records.map { it.fromPage to it.toPage })
    }

    @Test
    fun `only a reversal in the foreground resumes reading`() {
        assertFalse(shouldResumeReaderSession(false, false, Lifecycle.State.RESUMED))
        assertFalse(shouldResumeReaderSession(false, true, Lifecycle.State.RESUMED))
        assertFalse(shouldResumeReaderSession(true, true, Lifecycle.State.RESUMED))
        assertFalse(shouldResumeReaderSession(true, false, Lifecycle.State.CREATED))
    }
}
