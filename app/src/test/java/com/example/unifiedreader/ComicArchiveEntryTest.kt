package com.example.unifiedreader

import java.io.File
import java.io.IOException
import kotlin.coroutines.EmptyCoroutineContext
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ComicArchiveEntryTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `actual writes are checked and only bounded entries can reach the byte consumer`() {
        val chunks = ByteArray(8192)
        val reader = ComicEntryReader<Long>(bytes = { it.size.toLong() })
        assertEquals(ComicEntryHeapLimit.toLong(), reader.extract(folder.root, ComicEntryHeapLimit.toLong(), EmptyCoroutineContext) {
            repeat(ComicEntryHeapLimit / chunks.size) { _ -> it.write(chunks) }
        })
        assertNull(reader.extract(folder.root, Int.MAX_VALUE.toLong() + 1, EmptyCoroutineContext) { error("must skip") })
        assertThrows(IOException::class.java) {
            reader.extract(folder.root, 1, EmptyCoroutineContext) { it.write(chunks) }
        }
        assertThrows(IOException::class.java) {
            reader.extract(folder.root, 2, EmptyCoroutineContext) { it.write(1) }
        }
    }

    @Test
    fun `cancellation and failed consumer remove temporary files`() {
        val job = Job()
        val reader = ComicEntryReader<Unit>(bytes = { error("unexpected bytes") }, file = { throw IOException() })
        assertThrows(CancellationException::class.java) {
            reader.extract(folder.root, Long.MAX_VALUE, job) {
                it.write(1)
                job.cancel()
                it.write(2)
            }
        }
        assertTrue(folder.root.listFiles()!!.isEmpty())
        assertThrows(IOException::class.java) {
            reader.extract(folder.root, -1, EmptyCoroutineContext) { it.write(1) }
        }
        assertTrue(folder.root.listFiles()!!.isEmpty())
    }

    @Test
    fun `solid pages stay on disk and cancelled extractions leave no partial cache`() {
        val directory = File(folder.root, "book")
        val reader = ComicEntryReader<Long>(bytes = { error("unexpected bytes") }, file = File::length)
        fun extract(cancel: Boolean) = withSolidArchiveEntry(directory, "page", {
            reader.cached(it, EmptyCoroutineContext)
        }) { open ->
            open("page").use { stream ->
                val chunk = ByteArray(8192)
                repeat(1024) { stream.write(chunk) }
            }
            if (cancel) throw CancellationException()
        }
        assertThrows(CancellationException::class.java) { extract(true) }
        assertFalse(directory.exists())
        assertEquals(8L * 1024 * 1024, extract(false))
        assertEquals(8L * 1024 * 1024, extract(true))
    }
}
