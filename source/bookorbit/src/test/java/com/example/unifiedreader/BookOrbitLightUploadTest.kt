package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalReadingSessionInput
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitLightUploadTest {
    private val shelf = "bookorbit:shelf:1"
    private val sample = OrbitLightSample(12)

    @Test
    fun emptyQueueDoesNotLetLightRefreshReplaceTheReadersFile() = runTest {
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            sample.updates = listOf(2)
            sample.replaceSecondFile = true
            device.light()
            val original = device.writer.rows.items.single { it.remoteId == "2" }
            assertEquals("2", original.toDomainOrNull()?.remoteFileId)
            assertTrue(2 !in device.details())
            assertTrue(2L in checkNotNull(device.credentials.index.read(device.session)).deferred)
        }
    }

    @Test
    fun eachPendingKindAloneBlocksReadingAndSurvivesFastSyncUnchanged() = runTest {
        OrbitReadingDevice(sample::answer).use { device ->
            val lists = OrbitLists(device)
            val catalog = lists.catalog()
            catalog.sync(device.session) {}
            seed(device, lists)
            val places = device.reader.progressByItemIdFlow.value
            val journal = device.rows.snapshot()
            val marks = device.marks()
            val settings = device.db.listPreferenceDao()
            val edits = settings.settingsWithPrefix("orbit:")
            val rereads = device.rows.rereads()
            val transitions = settings.settingsWithPrefix("orbit-transition:")
            assertEquals(1, transitions.size)
            assertEquals(2, edits.size)
            assertEquals(5_000L, journal.getValue(3L.localKey()).sessions.single().durationMillis)
            sample.updates = (1..12).toList()
            sample.further = true
            sample.replaceSecondFile = true
            repeat(2) {
                device.light(catalog)
                device.assertPullOnly()
                assertEquals(if (it == 0) listOf(10) else emptyList<Int>(), device.details())
                assertEquals(if (it == 0) 9 else 5, device.calls.size)
                assertEquals(places.filterKeys { id -> id != 10L.localKey() },
                    device.reader.progressByItemIdFlow.value.filterKeys { id -> id != 10L.localKey() })
                assertEquals(journal - 10L.localKey(), device.rows.snapshot() - 10L.localKey())
                assertEquals("2", device.writer.rows.items.single { row -> row.remoteId == "2" }.toDomainOrNull()?.remoteFileId)
                assertEquals(marks, device.marks())
                assertEquals(edits, settings.settingsWithPrefix("orbit:"))
                assertEquals(rereads, device.rows.rereads())
                assertEquals(transitions, settings.settingsWithPrefix("orbit-transition:"))
                val index = checkNotNull(device.credentials.index.read(device.session))
                assertEquals(setOf(10L), index.fingerprints.keys)
                assertTrue(device.session.goneItems.isEmpty())
            }
            device.reader.clearProgress(2L.localKey())
            device.light(catalog)
            assertTrue(device.details().isEmpty())
            assertEquals("2", device.writer.rows.items.single { it.remoteId == "2" }.toDomainOrNull()?.remoteFileId)
        }
    }

    @Test
    fun shelfEditDuringDetailDefersBothPositionAndFingerprint() = runTest {
        OrbitReadingDevice(sample::answer).use { device ->
            val lists = OrbitLists(device)
            val catalog = lists.catalog()
            device.refresh()
            val item = orbitItem(2, 2)
            val before = device.reader.getProgress(item)
            sample.further = true
            device.beforeResponse = { call ->
                if (call.route == "GET books/2") lists.edits.write(device.session) {
                    lists.edits.put(device.session, shelf, OrbitListChange(item.id, item.libraryId, true, 1000L))
                }
            }
            device.light(catalog)
            assertEquals(before, device.reader.getProgress(item))
            val index = checkNotNull(device.credentials.index.read(device.session))
            assertTrue(2L in index.deferred)
            assertTrue(2L !in index.fingerprints)
            assertEquals(item.id, lists.edits.pending(device.session, shelf).single().itemId)
        }
    }

    private suspend fun seed(device: OrbitReadingDevice, lists: OrbitLists) {
        val place = ReaderProgressSnapshot(
            1L.localKey(), LocatorType.CFI, cfi = "epubcfi(/6/2!/4/2)", percent = 0.8,
            syncState = SyncState.DIRTY, updatedAtEpochMillis = 1000L,
        )
        device.reader.put(place)
        device.reader.put(place.copy(itemId = 2L.localKey(), syncState = SyncState.FAILED))
        device.journal.recordReadingSession(JournalReadingSessionInput(orbitItem(3, 3), 1000, 6000, syncState = SyncState.DIRTY))
        device.journal.saveJournalEntry(orbitItem(4, 4), 9, "")
        device.journal.saveJournalEntry(orbitItem(5, 5), null, "Sample review")
        val store = device.store()
        store.add(store.bind(AnnotationItem(orbitItem(6, 6))), HighlightPassage("{}", "Sample", 0.1), AnnotationColor.Pink)
        val mark = device.marks().single().copy(remoteId = "5", deletedAtEpochMillis = 2000L, syncState = "DIRTY")
        device.db.annotationDao().upsert(mark)
        lists.edits.write(device.session) {
            for ((id, list) in listOf(7L to shelf, 8L to WANT_LIST)) {
                lists.edits.put(device.session, list, OrbitListChange(id.localKey(), orbitItem().libraryId, true, 1000L))
            }
        }
        device.rows.requestAgain(device.session, orbitItem(9, 9))
        device.rows.write {
            val read = getReadingEventsForItem(11L.localKey()).single()
            insertReadingEvent(read.copy(syncState = SyncState.DIRTY.name))
            device.db.listPreferenceDao().beginTransition(device.session, 12L, BookOrbitStatus.ON_HOLD)
        }
    }
}
