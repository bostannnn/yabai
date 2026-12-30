package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import java.time.Instant
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitPositionSyncTest {
    private val item = orbitItem()
    private val edited = "2025-11-12T04:50:00Z"
    private val time = Instant.parse(edited).toEpochMilli()
    private val pending = ReaderProgressSnapshot(
        item.id, LocatorType.PERCENT, percent = 0.125, syncState = SyncState.DIRTY, updatedAtEpochMillis = time,
    )

    @Test
    fun realEchoOfTwoThirdsRequiresExactLocators() {
        val book = orbitItem(format = FormatType.CBZ)
        val write = pending.copy(locatorType = LocatorType.PAGE, page = 1).orbitWrite(book, 3)
        val echo = BookOrbitReadingProgress(book.fileId, 66.666664, edited, page = 2)
        assertTrue(write.matches(echo))
        assertTrue(!write.matches(echo.copy(page = 1)))
        assertTrue(!write.matches(echo.copy(cfi = "epubcfi(/2)")))
        assertTrue(!write.copy(page = 1).matches(echo.copy(page = 0)))
    }

    @Test
    fun firstMiddleAndLastPagesRoundTripWithOrWithoutWirePage() {
        for (format in listOf(FormatType.PDF, FormatType.CBZ)) {
            val book = orbitItem(format = format).copy(pageCount = 11)
            for (index in listOf(0, 5, 10)) {
                val write = pending.copy(locatorType = LocatorType.PAGE, page = index).orbitWrite(book, 11)
                assertEquals(index + 1, write.page)
                assertEquals((index + 1) / 11.0 * 100, write.percentage, 0.00001)
                val echo = BookOrbitReadingProgress(book.fileId, write.percentage.toFloat().toDouble(), edited, page = write.page)
                assertTrue(write.matches(echo))
                assertEquals(index, echo.position(book, false).page)
                val fraction = echo.copy(page = null)
                assertEquals(index, fraction.position(book, false).page)
                assertEquals(LocatorType.PERCENT, fraction.position(book.copy(pageCount = null), false).locatorType)
            }
        }
    }

    @Test
    fun pdfProgressIsOneBasedAndAnnotationsStayZeroBased() {
        // The position write fixture is a comic. The annotation fixture exposes both page conventions.
        val sample = Json.parseToJsonElement(fixture("annotations")).jsonArray[1].jsonObject
        val index = sample.getValue("page").jsonObject.getValue("page").jsonPrimitive.int
        assertEquals(sample.getValue("pageno").jsonPrimitive.int - 1, index)
        val pdf = orbitItem(format = FormatType.PDF)
        val page = pending.copy(locatorType = LocatorType.PAGE, page = index, percent = null).orbitWrite(pdf, 10)
        assertEquals(3, page.page)
        assertEquals(30.0, page.percentage, 0.00001)
    }

    @Test
    fun savedAndSupersededUseFileIdsAndOneBasedPages() = runTest {
        val cfi = "epubcfi(/6/8!/4/2/1:0)"
        val locator = """{"href":"a","locations":{"fragments":["anchor","$cfi"]}}"""
        val pdf = orbitItem(5069, 5037, FormatType.PDF)
        OrbitReadingDevice { call ->
            if (call.route == "PUT reading-progress") fixture("reading-progress-write") else "{}"
        }.use { device ->
            device.reader.put(pending.copy(locatorType = LocatorType.CFI, cfi = locator))
            device.reader.put(
                pending.copy(itemId = pdf.id, locatorType = LocatorType.PAGE, page = 0, updatedAtEpochMillis = time - 180_000),
            )
            assertTrue(device.sync.pushPendingProgress(listOf(item, pdf)).isEmpty())
            val writes = device.calls.single { it.route.startsWith("PUT") }.json.getValue("writes").jsonArray
            val first = writes.first().jsonObject
            assertEquals("2319", first["fileId"].toString())
            assertEquals(edited, first.getValue("editedAt").jsonPrimitive.content)
            assertEquals("12.5", first["percentage"].toString())
            assertEquals(cfi, first.getValue("text").jsonObject.getValue("cfi").jsonPrimitive.content)
            assertEquals("""{"page":1}""", writes.last().jsonObject["text"].toString())
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            val newer = checkNotNull(device.reader.getProgress(pdf))
            assertEquals(3, newer.page)
            assertEquals(0.133, checkNotNull(newer.percent), 0.00001)
            assertEquals(SyncState.CLEAN, newer.syncState)
        }
    }

    @Test
    fun batchesSettleSeparatelyAndNeverSettleANewPageTurn() = runTest {
        val items = (1L..26L).map { orbitItem(it, it) }
        val sizes = mutableListOf<Int>()
        lateinit var device: OrbitReadingDevice
        device = OrbitReadingDevice { call ->
            if (!call.route.startsWith("PUT")) return@OrbitReadingDevice "{}"
            val writes = call.json.getValue("writes").jsonArray
            sizes += writes.size
            if (sizes.size == 2) throw java.net.ConnectException()
            device.reader.put(pending.copy(itemId = items.first().id, updatedAtEpochMillis = time + 1))
            call.savedProgress()
        }
        device.use {
            items.forEach { device.reader.put(pending.copy(itemId = it.id)) }
            assertEquals(1, device.sync.pushPendingProgress(items).size)
            assertEquals(listOf(25, 1), sizes)
            assertEquals(listOf(items.first(), items.last()), items.filter { device.reader.getProgress(it)?.syncState == SyncState.DIRTY })
        }
    }

    @Test
    fun openingPullsNewerAndSendsOnlyNewerLocal() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET reading-progress" ->
                    """{"items":[{"fileId":2319,"percentage":24,"updatedAt":"$edited","text":{"cfi":"unknown"}}]}"""
                "PUT reading-progress" -> call.savedProgress()
                else -> "{}"
            }
        }.use { device ->
            device.reader.put(pending.copy(updatedAtEpochMillis = time - 180_000))
            device.sync.syncItem(item)
            val restored = checkNotNull(device.reader.getProgress(item))
            assertEquals(0.24, restored.percent)
            assertEquals(LocatorType.PERCENT, restored.locatorType)
            assertEquals(SyncState.CLEAN, restored.syncState)
            device.reader.put(pending.copy(updatedAtEpochMillis = time + 1))
            device.sync.syncItem(item)
            assertEquals(1, device.calls.count { it.route.startsWith("PUT") })
            assertEquals(0.125, device.reader.getProgress(item)?.percent)
        }
    }

    @Test
    fun unreadNeedsANewerTimestampAndNeverClearsDirty() = runTest {
        OrbitReadingDevice { error("No request expected") }.use { device ->
            val unread = BookOrbitReadStatus("unread", updatedAt = edited)
            fun pull() = device.reader.progressStoreForPull().use { it.acceptOrbitPosition(item, unread, null) }
            device.reader.put(pending.copy(updatedAtEpochMillis = time - 1))
            pull()
            assertEquals(SyncState.DIRTY, device.reader.getProgress(item)?.syncState)
            device.reader.put(pending.copy(syncState = SyncState.CLEAN, updatedAtEpochMillis = time + 1))
            pull()
            assertEquals(time + 1, device.reader.getProgress(item)?.updatedAtEpochMillis)
            device.reader.put(pending.copy(syncState = SyncState.CLEAN, updatedAtEpochMillis = time - 1))
            pull()
            assertNull(device.reader.getProgress(item))
        }
    }

    @Test
    fun onlyExplicitSupersededBeatsThePullToleranceEvenIfDetailFails() = runTest {
        val stamp = "2025-11-12T04:51:00Z"
        val remote = """{"fileId":2319,"percentage":55,"updatedAt":"$stamp"}"""
        var status = "unknown"
        var sent = false
        OrbitReadingDevice { call ->
            when {
                call.route == "PUT reading-progress" -> {
                    sent = true
                    """{"results":[{"fileId":2319,"status":"$status","progress":$remote}]}"""
                }
                sent -> throw java.net.ConnectException()
                else -> "{}"
            }
        }.use { device ->
            device.reader.put(pending)
            device.reader.progressStoreForPull().use { store ->
                val pulled = com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress(2319, 55.0, stamp)
                store.acceptOrbitPosition(item, null, pulled)
            }
            assertEquals(pending, device.reader.getProgress(item))
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isNotEmpty())
            assertEquals(pending, device.reader.getProgress(item))
            status = "superseded"
            sent = false
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isNotEmpty())
            val stored = checkNotNull(device.reader.getProgress(item))
            assertEquals(SyncState.CLEAN, stored.syncState)
            assertEquals(0.55, stored.percent)
        }
    }
}
