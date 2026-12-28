package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.model.runSuspendCatching
import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ImportedEpubFileTest {
    @get:Rule val folder = TemporaryFolder()
    private val modified = 1_800_000_000_000L

    @Test
    fun `overlapping opens and a later reopen copy an unchanged book once`() = runBlocking {
        val file = File(folder.root, "book.epub")
        val release = CompletableDeferred<Unit>()
        var opens = 0
        suspend fun prepare() = cachedEpub(file, { EpubMetadata(4, modified) }) {
            opens++
            release.await()
            "book".byteInputStream()
        }

        val first = async(start = CoroutineStart.UNDISPATCHED) { prepare() }
        val second = async(start = CoroutineStart.UNDISPATCHED) { prepare() }
        assertEquals(1, opens)
        val other = async(start = CoroutineStart.UNDISPATCHED) {
            cachedEpub(File(folder.root, "other.epub"), { null }) { "other".byteInputStream() }
        }
        assertTrue(other.isCompleted)
        assertEquals("other", other.await().readText())
        release.complete(Unit)
        assertEquals("book", first.await().readText())
        assertEquals(file, second.await())
        assertEquals(file, prepare())
        assertEquals(1, opens)
    }

    @Test
    fun `cancellation during a chunk leaves the previous book for the waiting opener`() = runBlocking {
        val file = folder.newFile("book.epub").apply { writeText("old!") }
        val release = CompletableDeferred<Unit>()
        var reads = 0
        val first = async(start = CoroutineStart.UNDISPATCHED) {
            val copying = this
            cachedEpub(file, { EpubMetadata(4, modified) }) {
                release.await()
                object : ByteArrayInputStream("bad!".toByteArray()) {
                    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
                        reads++
                        return super.read(buffer, offset, minOf(length, 2)).also { copying.cancel() }
                    }
                }
            }
        }
        val second = async(start = CoroutineStart.UNDISPATCHED) {
            cachedEpub(file, { EpubMetadata(4, modified) }) {
                assertEquals("old!", file.readText())
                "good".byteInputStream()
            }
        }
        assertTrue(second.isActive)
        release.complete(Unit)
        first.join()
        assertTrue(first.isCancelled)
        assertEquals("good", second.await().readText())
        assertEquals(1, reads)
        assertEquals(listOf(file), folder.root.listFiles()?.toList())
    }

    @Test
    fun `cancellation on stream close prevents publication`() = runBlocking {
        val file = folder.newFile("book.epub").apply { writeText("old!") }
        val first = async {
            val copying = this
            cachedEpub(file, { null }) {
                object : ByteArrayInputStream("bad!".toByteArray()) {
                    override fun close() = copying.cancel()
                }
            }
        }
        first.join()
        assertTrue(first.isCancelled)
        assertEquals("old!", file.readText())
        assertEquals(listOf(file), folder.root.listFiles()?.toList())
    }

    @Test
    fun `changed or truncated copies are replaced and a short read leaves the last whole book`() = runBlocking {
        val file = folder.newFile("book.epub")
        file.writeText("old!")
        assertTrue(file.setLastModified(modified - 2000))
        val metadata = { EpubMetadata(4, modified) }
        cachedEpub(file, metadata) { "new!".byteInputStream() }
        assertEquals("new!", file.readText())
        file.writeText("n")
        assertTrue(file.setLastModified(modified))
        cachedEpub(file, metadata) { "full".byteInputStream() }
        assertEquals("full", file.readText())

        val error = runSuspendCatching {
            cachedEpub(file, { EpubMetadata(8, modified) }) { "part".byteInputStream() }
        }.exceptionOrNull()
        assertTrue(error is IOException)
        assertEquals("full", file.readText())
        assertEquals(listOf(file), folder.root.listFiles()?.toList())
    }
}
