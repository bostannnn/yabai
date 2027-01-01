package com.example.unifiedreader

import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.async
import kotlinx.coroutines.plus
import kotlinx.coroutines.supervisorScope
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class ComicPreviewJobsTest {
    @Test
    fun `a cached preview skips the occupied warming permit without a second read`() = runTest {
        val memory = ComicPageMemoryCaches()
        val coordinator = ReaderWorkCoordinator()
        val reads = mutableListOf<String>()
        suspend fun warm() = memory.warmPreviewIfMissing("page", coordinator) {
            reads += "page"
            memory.previewBytesCache.put("page", byteArrayOf(1))
        }
        warm()
        memory.previewPrefetchSemaphore.withPermit {
            val cached = async { warm() }
            runCurrent()
            assertTrue(cached.isCompleted)
        }
        assertEquals(listOf("page"), reads)
    }

    @Test
    fun `a throwing worker reports its failure and a fresh window can use the same key`() = runTest {
        val failures = mutableListOf<Throwable>()
        val failure = IllegalStateException("preview failed")
        val handler = CoroutineExceptionHandler { _, error -> failures += error }
        supervisorScope {
            val jobs = ComicPreviewJobs(this + handler, "PreviewTest")
            val window = ComicPreviewJobs.Window("book", "key", priorityPageIndex = null)
            jobs.retargetEntries(window, listOf("broken")) { throw failure }
            advanceUntilIdle()
            assertTrue(failures.single() is IllegalStateException)
            assertEquals(failure.message, failures.single().message)

            val warmed = mutableListOf<String>()
            jobs.retargetEntries(window, listOf("fresh")) { warmed += it }
            advanceUntilIdle()
            assertEquals(listOf("fresh"), warmed)
        }
    }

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
