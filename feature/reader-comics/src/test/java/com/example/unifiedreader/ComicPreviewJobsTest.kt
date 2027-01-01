package com.example.unifiedreader

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class ComicPreviewJobsTest {
    @Test
    fun `two workers claim entries before the loader permit and each entry is claimed once`() = runTest {
        val jobs = ComicPreviewJobs(this, "PreviewTest")
        val gate = CompletableDeferred<Unit>()
        val started = mutableListOf<String>()
        val window = ComicPreviewJobs.Window("book", "key", priorityPageIndex = 1)
        jobs.retargetEntries(window, listOf("a", "b", "c", "d")) { entry ->
            started += entry
            gate.await()
        }
        runCurrent()
        assertEquals(listOf("b", "a"), started)
        gate.complete(Unit)
        advanceUntilIdle()
        assertEquals(listOf("b", "a", "c", "d"), started)
    }

    @Test
    fun `late cancellation cannot untrack the replacement with the same key`() = runTest {
        val jobs = ComicPreviewJobs(this, "PreviewTest")
        val finishing = CompletableDeferred<Unit>()
        val replacement = CompletableDeferred<Unit>()
        val started = mutableListOf<String>()
        val first = ComicPreviewJobs.Window("book", "key", priorityPageIndex = 0)
        val next = ComicPreviewJobs.Window("book", "key", priorityPageIndex = null)
        jobs.retargetEntries(first, listOf("old")) { entry ->
            started += entry
            withContext(NonCancellable) { finishing.await() }
        }
        runCurrent()
        jobs.retargetEntries(next, listOf("new")) { entry ->
            started += entry
            replacement.await()
        }
        runCurrent()
        finishing.complete(Unit)
        runCurrent()
        val equivalent = ComicPreviewJobs.Window("book", "key", priorityPageIndex = -1)
        jobs.retargetEntries(equivalent, listOf("duplicate")) { started += it }
        replacement.complete(Unit)
        advanceUntilIdle()
        assertEquals(listOf("old", "new"), started)
    }
}
