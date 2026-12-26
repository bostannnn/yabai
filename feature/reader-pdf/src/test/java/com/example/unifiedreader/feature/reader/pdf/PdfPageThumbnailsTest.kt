package com.example.unifiedreader.feature.reader.pdf

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class PdfPageThumbnailsTest {
    @Test
    fun `a plate uses a fallback until the page shape is known and bounds extreme formats`() {
        assertEquals(0.73f, pdfThumbnailAspect(0, 0), 0f)
        assertEquals(0.75f, pdfThumbnailAspect(300, 400), 0f)
        assertEquals(1.5f, pdfThumbnailAspect(600, 400), 0f)
        assertEquals(0.4f, pdfThumbnailAspect(1, 400), 0f)
        assertEquals(1.9f, pdfThumbnailAspect(400, 1), 0f)
    }

    @Test
    fun `reopening the strip reuses pictures and the least recently used page is evicted`() = runBlocking {
        val renders = mutableListOf<Int>()
        val cache = PdfThumbnailCache(2) { index -> Any().also { renders.add(index) } }
        val first = cache.load(0)
        cache.load(1)
        assertSame(first, cache.load(0))
        cache.load(2)
        assertSame(first, cache[0])
        assertNull(cache[1])
        cache.load(1)
        assertEquals(listOf(0, 1, 2, 1), renders)
        cache.close()
        assertNull(cache[1])
        assertNull(cache.load(2))
        assertEquals(4, renders.size)
    }

    @Test
    fun `overlapping strip and picker tiles share a render`() = runBlocking {
        val gate = CompletableDeferred<Unit>()
        var calls = 0
        val cache = PdfThumbnailCache(4) {
            calls++
            gate.await()
            Any()
        }
        val strip = async(start = CoroutineStart.UNDISPATCHED) { cache.load(1) }
        val picker = async(start = CoroutineStart.UNDISPATCHED) { cache.load(1) }
        gate.complete(Unit)
        assertSame(strip.await(), picker.await())
        assertEquals(1, calls)
    }

    @Test
    fun `leaving a tile cancels queued work and closing discards late results`() = runBlocking {
        val gate = CompletableDeferred<Unit>()
        val started = mutableListOf<Int>()
        val cache = PdfThumbnailCache(4) { page ->
            started.add(page)
            gate.await()
            page
        }
        val tiles = List(3) { page -> async(start = CoroutineStart.UNDISPATCHED) { cache.load(page) } }
        assertEquals(listOf(0, 1), started)
        tiles.last().cancelAndJoin()
        cache.close()
        gate.complete(Unit)
        assertNull(tiles[0].await())
        assertNull(tiles[1].await())
        assertNull(cache[0])
        assertEquals(listOf(0, 1), started)
    }
}
