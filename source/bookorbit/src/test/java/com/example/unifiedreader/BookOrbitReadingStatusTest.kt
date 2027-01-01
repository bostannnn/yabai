package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import java.net.ConnectException
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitReadingStatusTest {
    private val book = orbitItem()
    private val saved = ReaderProgressSnapshot(
        book.id, LocatorType.PERCENT, percent = 0.4, updatedAtEpochMillis = 100L, syncState = SyncState.DIRTY,
    )
    private val patch = "PATCH books/2351/status"

    private fun OrbitReadingDevice.stored() = db.readingStatusDao().current()[book.id]

    @Test
    fun unchangedOrdinaryDetailCannotEraseAHoldAcceptedDuringTheRequest() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":null}"""
                "GET reading-progress" -> """{"items":[]}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
            device.beforeResponse = { call ->
                if (call.route == "GET books/2351") {
                    device.db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.ON_HOLD)
                }
            }
            device.sync.syncItem(book)
            assertEquals(LibraryReadingStatus.ON_HOLD, device.stored())
        }
    }

    @Test
    fun detailAppliesANewerServerDropAndAnExplicitClear() = runTest {
        val active = book
        var detail = """{"id":2351,"readStatus":{"status":"abandoned"}}"""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> detail
                "GET reading-progress" -> """{"items":[]}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(active.toEntity(1)))
            device.beforeResponse = { call ->
                if (call.route == "GET books/2351") {
                    device.db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.ON_HOLD)
                }
            }
            device.sync.syncItem(active)
            assertEquals(LibraryReadingStatus.DROPPED, device.stored())
            // A fresh explicit clear is authoritative even when the structural item did not change.
            device.beforeResponse = {}
            detail = """{"id":2351}"""
            device.sync.syncItem(active)
            assertEquals(LibraryReadingStatus.DROPPED, device.stored())
            detail = """{"id":2351,"readStatus":null}"""
            device.sync.syncItem(active)
            assertNull(device.stored())
        }
    }

    @Test
    fun ordinaryUploadAndResetDoNotClearAHoldAcceptedDuringTheStatusRead() = runTest {
        for (reset in listOf(false, true)) {
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET books/2351" -> """{"id":2351,"readStatus":{"status":"reading"}}"""
                    "GET reading-progress" -> """{"items":[]}"""
                    "PUT reading-progress" -> call.savedProgress()
                    patch -> null
                    else -> error(call.route)
                }
            }.use { device ->
                device.db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
                device.reader.put(saved.copy(isExplicitUnreadReset = reset))
                device.beforeResponse = { call ->
                    if (call.route == "GET books/2351") {
                        device.db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.ON_HOLD)
                    }
                }
                assertTrue(device.sync.pushPendingProgress(listOf(book)).isEmpty())
                assertEquals(LibraryReadingStatus.ON_HOLD, device.stored())
                assertEquals(reset, device.calls.any { it.route == patch })
            }
        }
    }

    @Test
    fun newerDropObservedAfterPositionUploadReplacesLocalHold() = runTest {
        var uploaded = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> if (uploaded) {
                    """{"id":2351,"readStatus":{"status":"abandoned","updatedAt":"2026-01-01T00:00:00Z"}}"""
                } else """{"id":2351,"readStatus":{"status":"on_hold"}}"""
                "PUT reading-progress" -> call.savedProgress().also { uploaded = true }
                else -> error(call.route)
            }
        }.use { device ->
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
            device.db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.ON_HOLD)
            device.reader.put(saved)
            assertTrue(device.sync.pushPendingProgress(listOf(book)).isEmpty())
            assertEquals(LibraryReadingStatus.DROPPED, device.stored())
            assertTrue(device.calls.none { it.route == patch })
        }
    }

    @Test
    fun acknowledgedManualHoldRemovesWantToReadEvenWithNoResponseBody() = runTest {
        val active = book
        OrbitReadingDevice { null }.use { device ->
            val lists = OrbitLists(device, active)
            val wanted = BookOrbitReadStatus("want_to_read")
            lists.wanted.observe(device.session, active, wanted)
            val dao = device.db.userListDao()
            assertEquals(active.id, dao.getEntries(WANT_LIST).single().itemId)
            val writer = BookOrbitReadingStatusWriter(lists.queue, lists.wanted)
            writer.write(listOf(active), ReadingStatusAction.HOLD)
            assertTrue(dao.getEntries(WANT_LIST).isEmpty())
        }
    }

    @Test
    fun successfulHoldSurvivesRestartAndAServerResumeClearsIt() = runTest {
        val name = java.util.UUID.randomUUID().toString()
        val active = book
        OrbitReadingDevice(name) { null }.use { device ->
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(active.toEntity(1)))
            val writer = BookOrbitReadingStatusWriter(device.queue, OrbitLists(device).wanted)
            val change = SetReadingStatusUseCase(device.db, mapOf(book.sourceType to writer))
            assertEquals(ReadingStatusResult.APPLIED, change.book(active, ReadingStatusAction.HOLD))
            assertEquals("""{"status":"on_hold"}""", device.calls.single().body)
        }
        OrbitReadingDevice(name) { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"reading"}}"""
                "GET reading-progress" -> """{"items":[]}"""
                else -> error(call.route)
            }
        }.use { device ->
            assertEquals(LibraryReadingStatus.ON_HOLD, device.stored())
            device.sync.syncItem(book)
            assertNull(device.stored())
        }
    }

    @Test
    fun failedSecondPatchKeepsFirstAcknowledgedDrop() = runTest {
        val books = listOf(book, orbitItem(7, 8))
        OrbitReadingDevice { call ->
            if (call.route != patch) throw ConnectException()
            null
        }.use { device ->
            device.db.remoteCatalogDao().insertOrReplaceItems(books.map { it.toEntity(1) })
            val writer = BookOrbitReadingStatusWriter(device.queue, OrbitLists(device).wanted)
            val change = SetReadingStatusUseCase(device.db, mapOf(book.sourceType to writer))
            val progress = books.associate { it.id to ItemProgressSummary("", 0.5f) }
            assertEquals(ReadingStatusResult.SERVER_UNAVAILABLE, change.series(books, progress, ReadingStatusAction.DROP))
            assertEquals(listOf(patch, "PATCH books/7/status"), device.calls.map { it.route })
            assertEquals("""{"status":"abandoned"}""", device.calls.first().body)
            assertEquals(LibraryReadingStatus.DROPPED, device.stored())
            assertNull(device.db.readingStatusDao().current()[books.last().id])
        }
    }

    @Test
    fun failedResumeKeepsHoldAndCleanPlaceUntilNextSave() = runTest {
        var status = "on_hold"
        var offline = true
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status"}}"""
                "PUT reading-progress" -> call.savedProgress()
                patch -> {
                    if (offline) throw ConnectException()
                    status = "reading"
                    null
                }
                else -> error(call.route)
            }
        }.use { device ->
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
            device.db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.ON_HOLD)
            device.reader.put(saved)
            assertTrue(device.sync.pushPendingProgress(listOf(book)).isEmpty())
            assertEquals(LibraryReadingStatus.ON_HOLD, device.stored())
            assertEquals(SyncState.CLEAN, device.reader.getProgress(book)?.syncState)
            offline = false
            for (time in listOf(200L, 300L)) {
                device.reader.put(saved.copy(updatedAtEpochMillis = time, percent = time / 400.0))
                assertTrue(device.sync.pushPendingProgress(listOf(book)).isEmpty())
                assertNull(device.stored())
            }
            val writes = device.calls.filter { it.route == patch }
            assertEquals(2, writes.size)
            assertTrue(writes.all { it.body == """{"status":"reading"}""" })
        }
    }

    @Test
    fun newerServerHoldIsStoredWhenFlushingAnActiveSave() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"on_hold","updatedAt":"2026-01-01T00:00:00Z"}}"""
                "PUT reading-progress" -> call.savedProgress()
                else -> error(call.route)
            }
        }.use { device ->
            val active = book
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(active.toEntity(1)))
            device.reader.put(saved)
            assertTrue(device.sync.pushPendingProgress(listOf(active)).isEmpty())
            assertEquals(LibraryReadingStatus.ON_HOLD, device.stored())
            assertTrue(device.calls.none { it.route == patch })
        }
    }
}
