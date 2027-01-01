package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitLightRetryTest {
    @Test
    fun fullAndLightCardsCarryStatusWithoutUpsertingAnUnchangedBook() = runTest {
        val sample = OrbitLightSample(2)
        var field = """"readStatus":{"status":"on_hold"},"""
        OrbitReadingDevice { call ->
            val reply = sample.answer(call)
            if (call.route == "POST books/query" || call.route == "GET books/1") {
                reply?.replaceFirst(""""readStatus":{"status":"read"},""", field)
            } else reply
        }.use { device ->
            device.refresh()
            val writer = device.writer
            val id = 1L.localKey()
            val first = checkNotNull(writer.lastDelta)
            assertEquals(LibraryReadingStatus.ON_HOLD, first.statuses.updates[id])
            assertEquals("EPUB", first.upsertItems.single { it.id == id }.remoteFileType)
            field = ""
            device.light()
            assertEquals(1, writer.commits)
            field = """"readStatus":{"status":"abandoned"},"""
            val result = device.fastSync() as SourceSyncExecutionResult.Success
            device.assertPullOnly()
            assertTrue(!result.hasCatalogChanges)
            val drop = checkNotNull(writer.lastDelta)
            assertEquals(mapOf(id to LibraryReadingStatus.DROPPED), drop.statuses.updates)
            assertTrue(drop.upsertItems.isEmpty())
            assertTrue(drop.removeItemIds.isEmpty())
            field = """"readStatus":null,"""
            device.light()
            assertEquals(mapOf(id to null), checkNotNull(writer.lastDelta).statuses.updates)
            assertEquals(2, writer.rows.items.size)
        }
    }

    @Test
    fun failureAtBook150KeepsMarksAndRetriesOnlyTheLast51Of200() = runTest {
        val sample = OrbitLightSample(200)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val old = device.session.changeMarks
            sample.updates = (1..200).toList()
            sample.failAt = 150
            assertTrue(runSuspendCatching { device.light() }.isFailure)
            assertEquals((1..150).toList(), device.details())
            assertEquals(old, device.session.changeMarks)
            sample.failAt = 0
            device.light()
            assertEquals((150..200).toList(), device.details())
            device.light()
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun promotionAndNewPageMemberCountEvenWithoutWireTimestamps() = runTest {
        val sample = OrbitLightSample(201)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.light()
            sample.newReading = listOf(201, 50)
            device.light()
            assertEquals(setOf(201, 50), device.details().toSet())
            device.light()
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun invalidUpdatedTimeStopsBeforePublishingAnything() = runTest {
        val sample = OrbitLightSample(201)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val old = device.session.changeMarks
            sample.updates = (2..200).toList()
            sample.brokenDate = true
            assertTrue(runSuspendCatching { device.light() }.isFailure)
            assertEquals(old, device.session.changeMarks)
            assertEquals(1, device.writer.commits)
        }
    }

    @Test
    fun eachMarkComesOnlyFromItsOwnWalk() = runTest {
        val sample = OrbitLightSample(2).apply { supplyReadTime = true }
        OrbitReadingDevice { call ->
            val response = sample.answer(call)
            when {
                call.route != "POST books/query" || call.sortField() == "addedAt" -> response
                call.sortField() == "updatedAt" -> response?.replace("\"lastReadAt\":\"$SAMPLE_MARK", "\"lastReadAt\":\"$SAMPLE_NEWER")
                else -> response?.replace("\"updatedAt\":\"$SAMPLE_MARK", "\"updatedAt\":\"$SAMPLE_NEWER")
            }
        }.use { device ->
            device.refresh()
            val old = device.session.changeMarks
            device.light()
            assertEquals(old, device.session.changeMarks)
        }
    }

    @Test
    fun newTiedVolumeUpdatesSiblingOrderGroupingAndCoverWithoutReadingIt() = runTest {
        val sample = OrbitLightSample(2).apply { sibling = true }
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val oldCover = device.writer.rows.items.single { it.remoteId == "1" }.toDomainOrNull()?.seriesCoverUrl
            device.catalog.showSeries(orbitItem().libraryId, true)
            val id = 1L.localKey()
            val snapshot = device.writer.rows
            device.writer.rows = snapshot.copy(statuses = snapshot.statuses + (id to LibraryReadingStatus.ON_HOLD))
            sample.series = true
            sample.updates = listOf(3)
            device.light()
            val items = device.writer.rows.items.mapNotNull { it.toDomainOrNull() }.associateBy { it.bookId }
            val sibling = items.getValue(1L)
            val added = items.getValue(3L)
            assertEquals(1, sibling.remoteSeries?.serverOrder)
            assertTrue(id !in checkNotNull(device.writer.lastDelta).statuses.updates)
            assertEquals(LibraryReadingStatus.ON_HOLD, device.writer.rows.statuses[id])
            assertEquals(true, sibling.remoteSeries?.grouped)
            assertTrue(oldCover != sibling.seriesCoverUrl)
            assertEquals(added.coverUrl, sibling.seriesCoverUrl)
            assertEquals(listOf(3), device.details())
        }
    }

    @Test
    fun receivedAttemptReplacesALocalFinishWithADifferentLocalId() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val id = 2L.localKey()
            val event = device.rows.snapshot().getValue(id).events.single { it.eventType == FINISHED }
            device.rows.write {
                deleteCleanReadingEventsForSourceItems(orbit.name, listOf(id))
                insertReadingEvent(event.copy(id = "Sample local", remoteEventId = "302").toEntity())
            }
            sample.further = true
            device.light()
            val events = device.rows.snapshot().getValue(id).events
            assertEquals("302", events.single { it.eventType == FINISHED }.remoteEventId)
        }
    }
}
