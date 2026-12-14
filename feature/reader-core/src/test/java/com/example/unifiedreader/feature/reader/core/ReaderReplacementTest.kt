package com.example.unifiedreader.feature.reader.core

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.yield
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderReplacementTest {
    private val book = ReadableItem(
        id = "book",
        libraryId = "library",
        sourceType = SourceType.KAVITA,
        title = "Book",
        format = FormatType.EPUB,
    )

    @Test
    fun failureAfterRemovalOffersDownloadAgainAndRetryReopensOnce() = runTest {
        val replacement = ReaderReplacement()
        var opens = 0
        var attempts = 0
        val action = ReaderDownloadAgain(isDownloaded = { false }, start = { ++attempts == 2 })
        fun start() = replacement.start(this, { action.start(book) }) { opens++ }
        start()
        start()
        yield()
        assertEquals(1, attempts)
        assertEquals(0, opens)
        val failure = (replacement.status as ReaderOpenStatus.Failed).failure
        assertEquals(
            listOf(ReaderErrorAction.DownloadAgain),
            readerErrorActions(failure, canRetry = true, canDownloadAgain = action.canStart(book, failure)),
        )
        assertFalse(action.canStart(book, ReaderOpenFailure.NotReadable))
        start()
        yield()
        assertNull(replacement.status)
        assertEquals(1, opens)
    }

    @Test
    fun leavingWhileFetchingIgnoresLateSuccessAndDoesNotCancelWork() = runTest {
        val replacement = ReaderReplacement()
        val transfer = CompletableDeferred<Boolean>()
        var opens = 0
        replacement.start(this, { transfer.await() }) { opens++ }
        yield()
        assertEquals(ReaderOpenStatus.Opening(ReaderOpeningStep.Fetching), replacement.status)
        replacement.leave()
        assertTrue(transfer.complete(true))
        yield()
        assertEquals(0, opens)
    }
}
