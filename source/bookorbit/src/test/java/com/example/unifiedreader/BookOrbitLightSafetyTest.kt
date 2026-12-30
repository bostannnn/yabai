package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalReadingSessionInput
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitLightSafetyTest {
    @Test
    fun lostIndexCannotTriggerFullSyncWithAnEmptyQueue() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.credentials.index.save(null)
            val result = device.fastSync() as SourceSyncExecutionResult.Failure
            assertEquals("Use Sync in Settings to update this library.", result.connection.message)
            assertTrue(device.calls.isEmpty())
        }
    }

    @Test
    fun omittedBooksKeepTheirRowsPlacesSittingsAndHighlightsWithoutSendingWaitingWork() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val item = orbitItem(500, 500)
            val position = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.3, syncState = SyncState.CLEAN)
            device.reader.put(position)
            device.journal.recordReadingSession(JournalReadingSessionInput(item, 1000, 6_000, syncState = SyncState.DIRTY))
            val store = device.store()
            store.add(store.bind(AnnotationItem(item)), HighlightPassage("{}", "Sample", 0.1), AnnotationColor.Blue)
            val mark = device.marks().single().copy(syncState = "CLEAN", remoteId = "1")
            device.db.annotationDao().upsert(mark)
            val previous = device.writer.rows.items.single { it.id == item.id }
            val waiting = orbitItem(501, 501)
            device.reader.put(position.copy(itemId = waiting.id, syncState = SyncState.FAILED))
            device.light()
            assertEquals(5, device.calls.size)
            assertEquals(SyncState.FAILED, device.reader.getProgress(waiting)?.syncState)
            assertEquals(previous, device.writer.rows.items.single { it.id == item.id })
            assertEquals(position, device.reader.getProgress(item))
            assertEquals(SyncState.DIRTY, device.rows.snapshot().getValue(item.id).sessions.single().syncState)
            assertEquals(mark, device.marks().single())
            assertTrue(device.session.goneItems.isEmpty())
        }
    }

    @Test
    fun missingBaselineCannotTriggerDeliveryOfWaitingWork() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            val item = orbitItem(2, 2)
            val row = ReaderProgressSnapshot(item.id, LocatorType.CFI, cfi = "epubcfi(/6/2)", syncState = SyncState.DIRTY)
            device.reader.put(row)
            assertTrue(device.fastSync() is SourceSyncExecutionResult.Failure)
            assertEquals(row, device.reader.getProgress(item))
            assertTrue(device.calls.isEmpty())
        }
    }

    @Test
    fun heldQueueSavesCardsAndRetriesReadingWhenReleased() = runTest {
        val sample = OrbitLightSample(2).apply { version = "3.15.0" }
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.credentials.save(device.session.copy(heldVersion = sample.version))
            sample.updates = listOf(3)
            device.light()
            assertEquals(5, device.calls.size)
            assertEquals(3, device.writer.rows.items.size)
            assertTrue(device.session.queueHeld)
            device.credentials.save(device.session.copy(heldVersion = null))
            device.light()
            assertEquals(listOf(3), device.details())
        }
    }

    @Test
    fun holdDuringDiscoveryDefersReadingUntilReleased() = runTest {
        val sample = OrbitLightSample(2).apply { version = "3.15.0" }
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            sample.updates = listOf(2)
            device.beforeResponse = { call ->
                if (call.route == "GET reading-history") {
                    device.credentials.save(device.session.copy(heldVersion = sample.version))
                }
            }
            device.light()
            assertEquals(5, device.calls.size)
            assertTrue(device.session.queueHeld)
            assertTrue(device.writer.rows.items.any { it.title == "Sample 2 updated" })
            device.beforeResponse = {}
            device.credentials.save(device.session.copy(heldVersion = null))
            device.light()
            assertEquals(listOf(2), device.details())
        }
    }

    @Test
    fun changedAddressChecksInstanceBeforeUsingTheAccount() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val old = device.session
            device.credentials.save(old.copy(activeBaseUrl = old.baseUrl.replaceFirst("http:", "https:")))
            sample.instance = "Sample replacement"
            assertTrue(runSuspendCatching { device.light() }.isFailure)
            assertEquals(listOf("GET app-info"), device.calls.map { it.route })
            assertEquals(old.changeMarks, device.session.changeMarks)
            sample.instance = "Sample"
            sample.version = "3.15.0"
            device.light()
            assertEquals("GET app-info", device.calls.first().route)
            assertEquals(sample.version, device.session.serverVersion)
            device.light()
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun cachedInspectionDoesNotUndoANewerVersionAndHold() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.beforeResponse = { call ->
                if (call.route == "GET auth/me") {
                    device.credentials.save(device.session.copy(serverVersion = "3.15.0", heldVersion = "3.15.0"))
                }
            }
            sample.updates = listOf(2)
            device.light()
            assertTrue(device.session.queueHeld)
            assertEquals("3.15.0", device.session.serverVersion)
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun unfinishedChoiceAndPendingSelectionMakeNoRequestsOrWrites() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val start = device.session
            for (session in listOf(start.copy(librarySync = LibrarySyncState()), start.copy(requestedLibraries = start.librarySync.ids))) {
                device.credentials.save(session)
                assertEquals(SourceSyncExecutionResult.ChooseLibraries, device.fastSync())
                assertEquals(session, device.session)
                assertTrue(device.calls.isEmpty())
            }
        }
    }

    @Test
    fun encryptedSessionWithoutMarksLoadsAndNewMarksRoundTrip() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val prefs = context.credentialPreferences("Sample-${System.nanoTime()}")
        val cipher = object : GrimmoryCredentialCipher {
            override fun encrypt(value: String) = "encoded-" + value.reversed()
            override fun decrypt(value: String) = value.removePrefix("encoded-").reversed()
        }
        fun open() = SharedPreferencesBookOrbitCredentialStore(prefs, cipher)
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val old = device.session.copy(changeMarks = null, cardRevisions = mapOf(1L to "1:unread"))
            open().save(old)
            val restored = checkNotNull(open().sessionFlow.value)
            assertEquals(old, restored)
            assertNull(restored.changeMarks)
            open().save(device.session)
            assertTrue(prefs.all.values.all { it.toString().startsWith("encoded-") })
            assertEquals(device.session, open().sessionFlow.value)
            open().clear()
        }
    }
}
